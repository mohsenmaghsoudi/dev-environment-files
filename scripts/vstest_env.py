"""Merge project variables into a private, per-run VSTest settings file."""

import json
import os
import sys
import xml.etree.ElementTree as ET


def child(parent, name):
    node = parent.find(name)
    return node if node is not None else ET.SubElement(parent, name)


def main(source, output):
    root = ET.parse(source).getroot() if source else ET.Element("RunSettings")
    variables = child(child(root, "RunConfiguration"), "EnvironmentVariables")
    for key, value in json.load(sys.stdin).items():
        if variables.find(key) is None:
            ET.SubElement(variables, key).text = value
    fd = os.open(output, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
    with os.fdopen(fd, "wb") as stream:
        ET.ElementTree(root).write(stream, encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    main(*sys.argv[1:])
