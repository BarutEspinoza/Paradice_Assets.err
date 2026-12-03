// © 2026 Byleem Codex.
#pragma once
#include "json.hpp"
#include "session.hpp"

namespace pm {
// Opciones del renderer en JSON -> SessionOptions (claves desconocidas = error).
SessionOptions parse_options(const Json& j);
}  // namespace pm
