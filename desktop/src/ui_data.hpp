// © 2026 Byleem Codex.
#pragma once
#include <cstddef>
namespace studio {
struct EmbeddedFile { const char* name; const unsigned char* data; size_t size; };
extern const EmbeddedFile kEmbedded[];
extern const size_t kEmbeddedCount;
}  // namespace studio
