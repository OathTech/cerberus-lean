"""Non-gating timings for liveness, tag tables, and driver tracing.

Run from the root of either built checkout on Linux with
    scripts/capped python3 tests/mem-scale-probes/access_costs.py
Add --large-tags for just the two-unit, 4,000-struct startup case.
Each timing covers one Lean process including startup, Cabs import, elaboration
and execution. The Cabs export and OCaml control run are outside the timing.
"""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile


def cases(large_tags):
    if large_tags:
        # Simple scalar functions avoid recursive tag compatibility work.
        tags = "".join(f"struct s{i} {{ int n; }};\n" for i in range(2000))
        yield "startup-4000", [
            tags + "extern int f(void); int main(void) { return f(); }\n",
            tags + "int f(void) { return 42; }\n",
        ]
        return
    body = "".join(f"int x{i}={i};\n" for i in range(100))
    body += "".join(f"x{i}+=1;\n" for i in range(100))
    for calls in (60, 240):
        yield f"locals-{calls}", [
            "static int f(void) { " + body + "return x41; }\n"
            f"int main(void) {{ int x=0; for(int i=0;i<{calls};i++) x=f(); return x; }}\n"
        ]
    for count in (0, 400):
        tags = "".join(f"struct s{i} {{ struct s{i} *next; }};\n" for i in range(count))
        item = "struct item { int n; };\n"
        yield f"cross-unit-{count}", [
            tags + item + "extern struct item f(struct item);\n"
            "int main(void) { struct item x={42}; for(int i=0;i<20;i++) x=f(x); return x.n; }\n",
            tags + item + "struct item f(struct item x) { return x; }\n",
        ]
    for count in (0, 600):
        tags = "".join(f"struct s{i} {{ int n; }};\n" for i in range(count))
        for kind, uses in [("scalar", "int a=42; int v=0; for(int i=0;i<500;i++) v=a;"),
                           ("member", "struct t a={42}; int v=0; for(int i=0;i<500;i++) v=a.x;")]:
            yield f"{kind}-{count}", [
                tags + "struct t {int x;}; int main(void) {" + uses + " return v;}\n"
            ]
    yield "stores", ["int main(void){int x=0; for(int i=0;i<10000;i++){ x=42; } return x;}\n"]


def measure(directory, name, sources):
    runtime = "_build/install/default"
    oracle = ["_build/default/backend/driver/main.exe", "--runtime=" + runtime]
    driver = ["lean_frontend/.lake/build/bin/cerberus-lean", "--batch", "--first", "--runtime", runtime]
    files = []
    inputs = []
    for i, source in enumerate(sources):
        c = directory / f"{name}-{i}.c"
        c.write_text(source)
        files.append(c)
        j = c.with_suffix(".json")
        with j.open("wb") as out:
            subprocess.run([*oracle, "--cabs-json", c], stdout=out, check=True, timeout=60)
        inputs.append(j)
    control = subprocess.run([*oracle, "--nolibc", "--exec", "--batch", "--mode=random", *files],
                             stdout=subprocess.PIPE, check=True, timeout=180)
    if not control.stdout.startswith(b'Defined {value: "Specified(42)"'):
        raise RuntimeError(f"{name} unexpected OCaml result {control.stdout!r}")
    stats = directory / "stats"
    for trial in (1, 2):
        run = subprocess.run(["/usr/bin/time", "-o", stats, "-f", "%e\t%U\t%M", *driver, *inputs],
                             stdout=subprocess.PIPE, check=True, timeout=180)
        if run.stdout != control.stdout:
            raise RuntimeError(f"{name} Lean {run.stdout!r} differs from OCaml {control.stdout!r}")
        print(name, trial, stats.read_text().strip(), sep="\t", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--large-tags", action="store_true", help="run only the 4,000-struct case")
    args = parser.parse_args()
    os.environ["LEAN_ABORT_ON_PANIC"] = "1"
    print("case\ttrial\twall_s\tuser_s\tpeak_KiB", flush=True)
    with tempfile.TemporaryDirectory(dir=os.environ.get("TMPDIR", ".tmp")) as scratch:
        for label, programs in cases(args.large_tags):
            measure(Path(scratch), label, programs)
