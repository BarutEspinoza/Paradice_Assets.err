// © 2026 Byleem Codex.
// Generadores adicionales (hito 5b) y vías de tren.
#include "tiles_int.hpp"

namespace pm {
RailSet build_rails(const TileCatalog&, const std::string& recipe_id, const Json&, uint64_t, int) {
  throw Error(E_ASSET, recipe_id + ": las vías aún no están implementadas");
}
std::string check_rails_edges(const RailSet&) { return ""; }
}  // namespace pm
