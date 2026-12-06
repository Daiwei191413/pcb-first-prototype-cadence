"""Check a flat Capture sheet with 2-point scalar wires on a read-only DSN snapshot."""
import argparse
from collections import Counter, defaultdict
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


def design_file(entry):
    if entry.suffix.lower() == ".dsn":
        return entry.resolve()
    if entry.suffix.lower() != ".opj":
        raise ValueError("Expected an OPJ or DSN")
    content = entry.read_bytes()
    try:
        content = content.decode("utf-8-sig")
    except UnicodeDecodeError:
        content = content.decode("mbcs")
    designs = re.findall(r'\(File\s+"([^"]+)"\s+\(Type\s+"Schematic Design"\)', content, re.I)
    if len(designs) != 1:
        raise ValueError(f"Expected one schematic design in OPJ, found {len(designs)}")
    return (entry.parent / designs[0]).resolve(strict=True)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read_snapshot(args, design, page):
    scratch = args.scratch.resolve(strict=True)
    if scratch.drive.upper() != "D:":
        raise ValueError("Choose an existing D: directory for scratch files")
    with tempfile.TemporaryDirectory(prefix="capture_read_", dir=scratch) as temp:
        snapshot = Path(temp) / "snapshot.dsn"
        original_hash = digest(design)
        shutil.copyfile(design, snapshot)
        if original_hash != digest(snapshot) or original_hash != digest(design):
            raise ValueError("The source changed during the snapshot")
        proc = subprocess.run(
            [str(args.tcl), str(Path(__file__).with_name("capture_scalar_readback.tcl")),
             snapshot.as_posix(), page, args.dll.as_posix()],
            cwd=temp, check=True, capture_output=True, timeout=90,
        )
        if digest(design) != original_hash:
            raise ValueError("The source changed during inspection; retry the snapshot")
        return original_hash, proc.stdout.decode("utf-8")


def check(rows, spec):
    issues = []
    def compare(label, actual, expected):
        if actual != expected:
            issues.append(f"{label}: actual {actual!r}; expected {expected!r}")

    compare("root", rows["ROOT"], [[spec["root"]]])
    compare("sibling pages", sorted(x[0] for x in rows["PAGE"]), sorted(spec["pages"]))
    compare("references and values", dict(rows["PART"]), spec["values"])
    compare("part count", len(rows["PART"]), len(spec["values"]))
    expected = {pin: net for net, pins in spec["nets"].items() for pin in pins}
    if len(expected) != sum(len(pins) for pins in spec["nets"].values()):
        raise ValueError("Expected pin assigned more than once")
    pins = {}
    anchors = set()
    for ref, pin, net, pin_type, nc, loc in rows["PIN"]:
        key = f"{ref}.{pin}"
        if key in pins: issues.append(f"Duplicate pin {key}")
        pins[key] = net
        compare(key, net, expected.get(key))
        if nc != "0": issues.append(f"{key} has a no-connect marker")
        anchors.add((net, loc))
    compare("pin inventory", sorted(pins), sorted(expected))
    compare("wire count", len(rows["WIRE"]), spec["wire_count"])
    if not rows["WIRE"]:
        issues.append("Zero native wires on requested electrical page")
    edges = defaultdict(set)
    degree = Counter()
    seen = set()
    for net, a, b, point_count, *markers in rows["WIRE"]:
        if a == b or point_count != "2":
            issues.append(f"{net} {a} to {b}: expected a nonzero two-point wire")
        pair = (net, *sorted((a, b)))
        if pair in seen: issues.append(f"Duplicate wire {pair}")
        seen.add(pair)
        edges[net, a].add((net, b))
        edges[net, b].add((net, a))
        degree.update([(net, a), (net, b)])
    ground = set()
    count = Counter()
    for name, loc, net in rows["GLOBAL"]:
        compare("global net at "+loc, net, name)
        count[name] += 1
        ground.add((net, loc))
    compare("global symbol counts", dict(count), spec.get("global_counts", {}))
    for anchor in sorted(anchors | ground):
        if anchor not in edges: issues.append(f"No same-net wire endpoint at {anchor}")
    for vertex, number in degree.items():
        if number == 1 and vertex not in anchors | ground: issues.append(f"Dangling wire at {vertex}")
    junctions = {vertex for vertex, number in degree.items() if number >= 3}
    requested = {(net, loc) for net, locations in spec["branches"].items() for loc in locations}
    compare("geometric wire branches", sorted(junctions), sorted(requested))
    visited = set()
    components = Counter()
    for vertex in edges:
        if vertex in visited: continue
        todo = [vertex]
        component = set()
        while todo:
            here = todo.pop()
            if here in component: continue
            component.add(here)
            todo.extend(edges[here] - component)
        visited.update(component)
        net = vertex[0]
        components[net] += 1
        if net in count and not component.intersection(ground):
            issues.append(f"{net} disconnected component without global at {vertex[1]}")
    for net in spec["nets"]:
        if net not in count: compare("continuous wire tree for "+net, components[net], 1)
    compare("wire net inventory", sorted(components), sorted(spec["nets"]))
    print(f"Parts {len(rows['PART'])}, pins {len(pins)}, named pin nets {len(set(pins.values())-{''})}, "
          f"wires {len(rows['WIRE'])}, wire branch locations {len(junctions)}, global symbols {sum(count.values())}")
    return issues


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("entry", type=Path)
    parser.add_argument("expectations", type=Path)
    parser.add_argument("--scratch", type=Path, required=True)
    install = Path("D:/Cadence/SPB_16.6/tools")
    parser.add_argument("--tcl", type=Path, default=install/"tcltk/8.4/bin/tclsh.exe")
    parser.add_argument("--dll", type=Path, default=install/"capture/orDb_Dll_Tcl.dll")
    args = parser.parse_args()
    spec = json.loads(args.expectations.read_text(encoding="utf-8-sig"))
    design = design_file(args.entry)
    file_hash, dump = read_snapshot(args, design, spec["page"])
    rows = defaultdict(list)
    for line in dump.splitlines():
        key, *fields = line.split("\t")
        rows[key].append(fields)
    print(f"DSN {design}\nSHA256 {file_hash}\nSheet {spec['root']} / {spec['page']}")
    errors = check(rows, spec)
    for error in errors: print("FAIL", error)
    if not errors: print("PASS: complete expected pin membership and wire endpoint geometry")
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(main())
