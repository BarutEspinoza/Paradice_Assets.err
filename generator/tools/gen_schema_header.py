# © 2026 Byleem Codex.
"""Genera engine/src/schema_data.hpp: los esquemas de parámetros (JSON) incrustados en la librería C++.
Uso (desde la raíz del repo):  python -m generator.tools.gen_schema_header
Hay una prueba (test_schema) que comprueba que el archivo está al día."""
import os

from .. import schema

DEST = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
                    "engine", "src", "schema_data.hpp")


def render():
    out = ["// © 2026 Byleem Codex.", "// GENERADO por `python -m generator.tools.gen_schema_header`. No editar a mano.",
           "// Esquemas de parámetros de los arquetipos (JSON canónico), idénticos a `python -m generator schema <arq>`.",
           "#pragma once", "", "namespace pm {", "struct SchemaText { const char* name; const char* json; };",
           "static const SchemaText kSchemaTexts[] = {"]
    for n in schema.names():
        text = schema.schema_json(n)
        assert ')JSON"' not in text
        out.append(f'    {{"{n}", R"JSON({text})JSON"}},')
    out += ["};", "}  // namespace pm", ""]
    return "\n".join(out)


if __name__ == "__main__":
    with open(DEST, "w", encoding="utf-8", newline="\n") as f:
        f.write(render())
    print("escrito", DEST)
