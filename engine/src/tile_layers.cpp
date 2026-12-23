// © 2026 Byleem Codex.
// Transiciones orgánicas entre terrenos (opt-in): rejilla dual con borde de ruido en coordenadas del mundo, labio del
// terreno superior, sombra sobre el inferior, briznas y orilla; superbloques de 8x8 variantes contra la repetición.
#include <algorithm>
#include <cmath>
#include <cstring>
#include <fstream>
#include "tiles_int.hpp"

namespace pm {

namespace {

constexpr int kPeriod = 8;

Rgb shade(const Rgb& c, double r, double g, double b) {
  return Rgb{{std::max(0, std::min(255, (int)std::lround(c.v[0] * r))), std::max(0, std::min(255, (int)std::lround(c.v[1] * g))),
              std::max(0, std::min(255, (int)std::lround(c.v[2] * b)))}};
}
void set_px(Image& im, int x, int y, const Rgb& c, int a = 255) {
  uint8_t* p = &im.rgba[((size_t)y * (size_t)im.w + (size_t)x) * 4];
  p[0] = (uint8_t)c.v[0]; p[1] = (uint8_t)c.v[1]; p[2] = (uint8_t)c.v[2]; p[3] = (uint8_t)a;
}
Rgb get_px(const Image& im, int x, int y) {
  const uint8_t* p = &im.rgba[((size_t)y * (size_t)im.w + (size_t)x) * 4];
  return Rgb{{p[0], p[1], p[2]}};
}
Rgb mean(const Image& im) {
  double r = 0, g = 0, b = 0;
  const size_t n = (size_t)im.w * (size_t)im.h;
  for (size_t i = 0; i < n; i++) { r += im.rgba[i * 4]; g += im.rgba[i * 4 + 1]; b += im.rgba[i * 4 + 2]; }
  return Rgb{{(int)(r / (double)n), (int)(g / (double)n), (int)(b / (double)n)}};
}
Image blank(int w, int h) {
  Image im;
  im.w = w; im.h = h;
  im.rgba.assign((size_t)w * (size_t)h * 4, 0);
  return im;
}

// Variación de baja frecuencia: manchas de varios tiles un poco más cálidas o más frías, con borde tramado.
void macro_variation(std::vector<Image>& frames, const Noise& N, int px, double strength) {
  const int k = std::max(1, px / 16);
  for (Image& im : frames)
    for (int y = 0; y < im.h; y++)
      for (int x = 0; x < im.w; x++) {
        const double u = (x + 0.5) / px, v = (y + 0.5) / px;
        const double n = N.fbm(u, v, 1, 1, 2, 301) + (N.rnd((uint32_t)(x / k), (uint32_t)(y / k), 3, 309) - 0.5) * 0.07;
        const Rgb c = get_px(im, x, y);
        if (n > 0.61) set_px(im, x, y, shade(c, 1.0 + 0.9 * strength, 1.0 + 0.6 * strength, 1.0 - 0.3 * strength));
        else if (n < 0.40) set_px(im, x, y, shade(c, 1.0 - strength, 1.0 - 0.7 * strength, 1.0 - 0.2 * strength));
      }
}

struct Edge {
  const Noise& N;
  const OrganicLayer& L;
  int px, mask;
  // campo en el punto (X, Y) del mundo (píxeles) para la pieza cuyo origen es (x0, y0); >= 0 dentro del terreno
  double at(int X, int Y, int x0, int y0) const {
    const double a = (X - x0 + 0.5) / px, b = (Y - y0 + 0.5) / px;
    const double w = ((mask & 1) ? (1 - a) * (1 - b) : 0.0) + ((mask & 2) ? a * (1 - b) : 0.0) + ((mask & 4) ? (1 - a) * b : 0.0) + ((mask & 8) ? a * b : 0.0);
    const int P = kPeriod * px;
    const double u = (pmod(X, P) + 0.5) / px, v = (pmod(Y, P) + 0.5) / px;
    return w - 0.5 + L.bias + L.amp * (N.fbm(u, v, 2, 2, 2, 41) - 0.5) * 2.4 + L.fine * (N.value(u, v, 6, 6, 43) - 0.5) * 2.0;
  }
};

struct EdgeColors { Rgb light, mid, dark, deep; bool shadow; };

// Una pieza de la rejilla dual: textura del superbloque recortada por la máscara, con labio, flecos y sombra.
void edge_tile(Image& atlas, int ax, int ay, const OrganicLayer& L, const Noise& N, int mask, int vx, int vy, int px, const EdgeColors& C) {
  if (!mask) return;
  const Image& T = L.super[0];
  const int P = kPeriod * px, x0 = vx * px - px / 2, y0 = vy * px - px / 2;
  const Edge E{N, L, px, mask};
  const int k = std::max(1, (int)std::lround(px / 16.0 - 0.01));   // grosor del contorno: 1 px hasta 24, 2 a 32
  const double s = px / 16.0;
  const bool grass = L.edge == "grass", hard = L.edge == "hard";
  for (int y = 0; y < px; y++)
    for (int x = 0; x < px; x++) {
      const int X = x0 + x, Y = y0 + y, WX = pmod(X, P), WY = pmod(Y, P);
      auto in = [&](int dx, int dy) { return E.at(X + dx, Y + dy, x0, y0) >= 0; };
      const double h = N.rnd((uint32_t)(WX / k), (uint32_t)(WY / k), 5, 71);
      const double col = N.rnd((uint32_t)(WX / k), (uint32_t)(WY / (4 * k)), 6, 73);
      Rgb c = get_px(T, WX, WY);
      if (in(0, 0)) {
        if (!in(0, k)) c = h > 0.84 && grass ? C.dark : C.deep;                     // canto inferior: contorno marcado
        else if (!in(0, 2 * k)) c = h > (grass ? 0.55 : 0.3) ? C.dark : C.mid;      // grosor del labio
        else if (!in(k, 0) || !in(-k, 0)) c = h > 0.35 ? C.dark : C.mid;
        else if (!in(0, -k)) c = h > 0.4 ? C.light : (hard ? c : C.mid);            // canto superior iluminado
        else if (grass && (!in(0, 3 * k) || !in(2 * k, 0)) && h > 0.8) c = C.light;
        set_px(atlas, ax + x, ay + y, c);
        continue;
      }
      // fuera: flecos, granos sueltos y sombra proyectada
      if (grass) {
        const int len = (int)std::lround((col > 0.82 ? 3 : (col > 0.55 ? 2 : (col > 0.30 ? 1 : 0))) * s);   // briznas hacia arriba
        bool blade = false;
        for (int d = 1; d <= len; d++) blade = blade || in(0, d);
        if (blade) { set_px(atlas, ax + x, ay + y, in(0, k) ? C.mid : C.light); continue; }
        if ((in(k, 0) && h > 0.72) || (in(-k, 0) && h < 0.22) || (in(0, -k) && h > 0.78)) { set_px(atlas, ax + x, ay + y, h > 0.5 ? C.dark : C.mid); continue; }
        if (in(2 * k, k) && h > 0.94) { set_px(atlas, ax + x, ay + y, C.light); continue; }
      } else if (!hard) {
        const bool n1 = in(0, k) || in(k, 0) || in(-k, 0) || in(0, -k), n2 = n1 || in(0, 2 * k) || in(2 * k, 0) || in(-2 * k, 0) || in(0, -3 * k);
        if ((n1 && h > 0.62) || (n2 && h > 0.92)) { set_px(atlas, ax + x, ay + y, h > 0.82 ? C.mid : c); continue; }
      }
      if (!C.shadow) continue;
      const Rgb sh{{22, 16, 34}};
      if (in(0, -k)) set_px(atlas, ax + x, ay + y, sh, 118);
      else if (in(0, -2 * k) || in(-k, -k)) set_px(atlas, ax + x, ay + y, sh, 66);
      else if (in(-k, 0)) set_px(atlas, ax + x, ay + y, sh, 48);
    }
}

// Orilla: agua somera, línea de espuma irregular y algún destello, en el lado del agua.
void shore_tile(Image& atlas, int ax, int ay, const OrganicLayer& L, const Noise& N, int mask, int vx, int vy, int px) {
  if (!mask || mask == 15) return;
  const int P = kPeriod * px, x0 = vx * px - px / 2, y0 = vy * px - px / 2;
  const Edge E{N, L, px, mask};
  const int k = std::max(1, (int)std::lround(px / 16.0 - 0.01));
  for (int y = 0; y < px; y++)
    for (int x = 0; x < px; x++) {
      const int X = x0 + x, Y = y0 + y;
      const double s = E.at(X, Y, x0, y0);
      const double a = (x + 0.5) / px, b = (y + 0.5) / px;
      const double w = ((mask & 1) ? (1 - a) * (1 - b) : 0.0) + ((mask & 2) ? a * (1 - b) : 0.0) + ((mask & 4) ? (1 - a) * b : 0.0) + ((mask & 8) ? a * b : 0.0);
      if (s >= 0 || w < 0.10) continue;   // lejos de tierra no hay orilla (si no, se vería el borde de la pieza)
      const double h = N.rnd((uint32_t)(pmod(X, P) / (2 * k)), (uint32_t)(pmod(Y, P) / k), 8, 91);
      const double d = -s + (N.value((pmod(X, P) + 0.5) / px, (pmod(Y, P) + 0.5) / px, 5, 5, 93) - 0.5) * 0.24;
      if (d < 0.13) set_px(atlas, ax + x, ay + y, h > 0.45 ? Rgb{{226, 244, 250}} : Rgb{{150, 204, 226}}, h > 0.45 ? 200 : 140);
      else if (d < 0.27) set_px(atlas, ax + x, ay + y, Rgb{{120, 196, 196}}, 100);
      else if (d < 0.36) set_px(atlas, ax + x, ay + y, h > 0.93 ? Rgb{{214, 238, 248}} : Rgb{{120, 190, 200}}, h > 0.93 ? 190 : 45);
    }
}

std::string edge_style(const std::string& gen, const std::string& recipe) {
  if (gen == "grass" || recipe.find("moss") != std::string::npos) return "grass";
  if (gen == "water" || gen == "lava") return "liquid";
  if (gen == "slabs" || gen == "planks" || gen == "bricks" || gen == "tiles" || gen == "marble" || gen == "carpet" || gen == "sidewalk" ||
      gen == "cobble" || gen == "parquet")
    return "hard";
  return "soft";
}

}  // namespace

void build_organic(const TileCatalog& cat, const Biome& bio, TilePack& p, uint64_t seed, const std::vector<std::string>& roles,
                   const std::vector<std::string>& recipes, const std::vector<Json>& params, const std::vector<uint64_t>& seeds) {
  const int px = p.px;
  Organic& O = p.organic;
  O.on = true; O.period = kPeriod; O.seed = seed;
  const std::string where = bio.source + ":" + bio.id;
  std::vector<std::string> order = {"water", "edge", "path", "floor_alt", "floor"};
  const Json* tr = bio.body.find("transitions");
  if (tr) {
    for (const auto& m : tr->members())
      if (m.first != "order" && m.first != "params" && m.first != "edges" && m.first != "stumps" && m.first != "macro")
        throw Error(E_ASSET, where + ".transitions." + m.first + ": clave desconocida (order, params, edges, stumps, macro)");
    if (tr->has("order")) {
      order.clear();
      for (const Json& x : tr->get("order").items()) order.push_back(x.str());
    }
    O.stumps = (int)tr->get_num("stumps", 0);
  }
  const double macro = tr ? tr->get_num("macro", 0.055) : 0.055;
  Noise N;
  N.W = N.H = kPeriod; N.tile_units = true;
  N.seed = (uint32_t)(seed * 2654435761ULL) ^ 0x5EEDu;
  std::set<Rgb> pal(p.palette.begin(), p.palette.end());
  auto make_super = [&](size_t i) {
    TileOut o = cat.render_super(recipes[i], params[i], seeds[i], px, kPeriod);
    for (const Rgb& c : o.palette) pal.insert(c);
    const Json* g = cat.recipe(recipes[i]).body.find("gen");
    const std::string gen = g ? g->get_str("type", "") : "";
    if (gen == "grass" || gen == "dirt" || gen == "sand" || gen == "snow" || gen == "water" || gen == "road")
      macro_variation(o.frames, N, px, gen == "water" ? macro * 1.3 : macro);
    return std::make_pair(o, gen);
  };
  for (const std::string& role : order) {
    const auto it = std::find(roles.begin(), roles.end(), role);
    if (it == roles.end()) continue;
    const size_t i = (size_t)(it - roles.begin());
    auto sg = make_super(i);
    OrganicLayer L;
    L.role = role;
    L.edge = edge_style(sg.second, recipes[i]);
    if (tr && tr->has("edges") && tr->get("edges").has(role)) L.edge = tr->get("edges").get(role).str();
    if (L.edge != "grass" && L.edge != "soft" && L.edge != "hard" && L.edge != "liquid")
      throw Error(E_ASSET, where + ".transitions.edges." + role + ": debe ser grass, soft, hard o liquid");
    L.super = sg.first.frames;
    L.amp = L.edge == "grass" ? 0.21 : (L.edge == "hard" ? 0.06 : 0.19);
    L.fine = L.edge == "grass" ? 0.10 : (L.edge == "hard" ? 0.05 : 0.08);
    L.bias = O.layers.empty() ? 0 : 0.035 * (double)(O.layers.size() - 1);
    O.layers.push_back(std::move(L));
  }
  for (const std::string& r : roles)
    if (r != "floor_in" && std::find(order.begin(), order.end(), r) == order.end())
      throw Error(E_ASSET, where + ".transitions.order: falta el rol '" + r + "'");
  const auto in = std::find(roles.begin(), roles.end(), std::string("floor_in"));
  if (in != roles.end()) O.inner = make_super((size_t)(in - roles.begin())).first.frames;

  const int n = kPeriod * kPeriod;
  for (size_t li = 1; li < O.layers.size(); li++) {
    OrganicLayer& L = O.layers[li];
    const Rgb m = mean(L.super[0]), below = mean(O.layers[li - 1].super[0]);
    // entre terrenos casi del mismo color (duna sobre arena) el labio va suave: un contorno oscuro parecería una grieta
    const bool faint = std::abs(m.v[0] - below.v[0]) + std::abs(m.v[1] - below.v[1]) + std::abs(m.v[2] - below.v[2]) < 60;
    const EdgeColors C = faint ? EdgeColors{shade(m, 1.14, 1.12, 1.04), m, shade(m, 0.93, 0.93, 0.95), shade(m, 0.85, 0.84, 0.88), false}
                               : EdgeColors{shade(m, 1.30, 1.26, 1.05), shade(m, 1.04, 1.03, 1.0), shade(m, 0.74, 0.76, 0.84), shade(m, 0.48, 0.50, 0.66), true};
    for (const Rgb& c : {C.light, C.mid, C.dark, C.deep}) pal.insert(c);
    L.atlas = blank(16 * px, n * px);
    for (int row = 0; row < n; row++)
      for (int mask = 1; mask < 16; mask++) edge_tile(L.atlas, mask * px, row * px, L, N, mask, row % kPeriod, row / kPeriod, px, C);
  }
  if (O.layers.size() > 1 && O.layers[0].role == "water") {
    const OrganicLayer& top = O.layers.back();
    O.shore = blank(16 * px, n * px);
    for (int row = 0; row < n; row++)
      for (int mask = 1; mask < 15; mask++) shore_tile(O.shore, mask * px, row * px, top, N, mask, row % kPeriod, row / kPeriod, px);
  }
  p.palette.assign(pal.begin(), pal.end());

  if (const Json* sc = bio.body.find("scatter")) {
    const std::vector<std::string> kinds = scatter_kinds();
    for (const Json& e : sc->items()) {
      ScatterRule r;
      for (const auto& m : e.members()) {
        const std::string& k = m.first;
        if (k == "kind") r.kind = m.second.str();
        else if (k == "on") for (const Json& x : m.second.items()) r.on.push_back(x.str());
        else if (k == "near") r.near = m.second.str();
        else if (k == "colors") for (const Json& x : m.second.items()) r.colors.push_back(hex_color(x.str().c_str()));
        else if (k == "density") r.density = m.second.num();
        else if (k == "radius") r.radius = m.second.num();
        else if (k == "boost") r.boost = m.second.num();
        else if (k == "cluster") r.cluster = clamp01(m.second.num());
        else if (k == "only") r.only = m.second.num() != 0;
        else if (k == "variants") r.variants = std::max(1, (int)m.second.num());
        else throw Error(E_ASSET, where + ".scatter." + k + ": clave desconocida");
      }
      if (std::find(kinds.begin(), kinds.end(), r.kind) == kinds.end()) throw Error(E_ASSET, where + ".scatter.kind: tipo desconocido '" + r.kind + "'");
      if (!r.near.empty() && r.near != "edge" && r.near != "water" && r.near != "wall" && r.near != "stump" && r.near != "rock")
        throw Error(E_ASSET, where + ".scatter.near: debe ser edge, water, wall, stump o rock");
      if (r.on.empty()) r.on.push_back("floor");
      O.scatter.push_back(std::move(r));
    }
  }
}

Image organic_ground(const TilePack& p, const std::vector<int>& cell, int mw, int mh, int frame, std::vector<uint8_t>* owner) {
  const Organic& O = p.organic;
  const int px = p.px, P = O.period * px;
  Image im = blank(mw * px, mh * px);
  if (O.layers.empty()) return im;
  const Image& base = O.layers[0].super[(size_t)frame % O.layers[0].super.size()];
  for (int y = 0; y < im.h; y++)
    for (int x = 0; x < im.w; x++) std::memcpy(&im.rgba[((size_t)y * (size_t)im.w + (size_t)x) * 4], &base.rgba[((size_t)(y % P) * (size_t)P + (size_t)(x % P)) * 4], 4);
  if (owner) owner->assign((size_t)im.w * (size_t)im.h, 0);
  auto at = [&](int x, int y) { return cell[(size_t)std::max(0, std::min(mh - 1, y)) * (size_t)mw + (size_t)std::max(0, std::min(mw - 1, x))]; };
  auto draw = [&](const Image& atlas, int li, int vx, int vy, int mask) {
    if (!mask) return;
    const int row = pmod(vy, O.period) * O.period + pmod(vx, O.period);
    for (int y = 0; y < px; y++)
      for (int x = 0; x < px; x++) {
        const int X = vx * px - px / 2 + x, Y = vy * px - px / 2 + y;
        if (X < 0 || Y < 0 || X >= im.w || Y >= im.h) continue;
        const uint8_t* s = &atlas.rgba[((size_t)(row * px + y) * (size_t)atlas.w + (size_t)(mask * px + x)) * 4];
        if (!s[3]) continue;
        uint8_t* d = &im.rgba[((size_t)Y * (size_t)im.w + (size_t)X) * 4];
        for (int k = 0; k < 3; k++) d[k] = (uint8_t)((s[k] * s[3] + d[k] * (255 - s[3]) + 127) / 255);
        if (owner && s[3] == 255 && li >= 0) (*owner)[(size_t)Y * (size_t)im.w + (size_t)X] = (uint8_t)li;
      }
  };
  auto corners = [&](int vx, int vy, int li, bool* exact) {
    const int c[4] = {at(vx - 1, vy - 1), at(vx, vy - 1), at(vx - 1, vy), at(vx, vy)};
    int mask = 0;
    for (int k = 0; k < 4; k++) {
      if (c[k] >= li) mask |= 1 << k;
      if (exact && c[k] == li) *exact = true;
    }
    return mask;
  };
  if (!O.shore.rgba.empty())
    for (int vy = 0; vy <= mh; vy++)
      for (int vx = 0; vx <= mw; vx++) draw(O.shore, -1, vx, vy, corners(vx, vy, 1, nullptr));
  for (size_t li = 1; li < O.layers.size(); li++)
    for (int vy = 0; vy <= mh; vy++)
      for (int vx = 0; vx <= mw; vx++) {
        bool exact = false;
        const int mask = corners(vx, vy, (int)li, &exact);
        if (exact) draw(O.layers[li].atlas, (int)li, vx, vy, mask);
      }
  return im;
}

void export_organic(const TilePack& p, const std::string& dir, const std::string& base) {
  const Organic& O = p.organic;
  auto save = [&](const std::string& name, const Image& im) {
    const std::vector<uint8_t> d = encode_png(im.rgba.data(), im.w, im.h);
    std::ofstream f(dir + "/" + name, std::ios::binary);
    if (!f) throw Error(E_IO, "no se pudo escribir " + dir + "/" + name);
    f.write((const char*)d.data(), (std::streamsize)d.size());
  };
  auto strip = [&](const std::vector<Image>& fr) {
    Image s = blank(fr[0].w * (int)fr.size(), fr[0].h);
    for (size_t i = 0; i < fr.size(); i++) blit_over(s, fr[i], (int)i * fr[0].w, 0);
    return s;
  };
  Json j = Json::object();
  j.set("tile_px", p.px);
  j.set("periodo", O.period);
  j.set("regla", "Rejilla dual: la capa se coloca desplazada (-px/2,-px/2). En el vértice (vx,vy) la máscara suma 1,2,4,8 por las celdas "
                 "arriba-izq, arriba-der, abajo-izq, abajo-der cuyo índice de capa es >= al de la capa; se omite si ninguna es exactamente "
                 "de esa capa. Atlas: columna = máscara, fila = (vy % periodo) * periodo + (vx % periodo). La capa base usa el superbloque "
                 "en (x % periodo, y % periodo). La orilla usa la máscara de la capa 1, sin omisiones.");
  Json layers = Json::array();
  for (size_t i = 0; i < O.layers.size(); i++) {
    const OrganicLayer& L = O.layers[i];
    Json o = Json::object();
    o.set("indice", (int)i); o.set("rol", L.role); o.set("borde", L.edge);
    const std::string sn = base + "_org_" + L.role + "_base.png";
    save(sn, strip(L.super));
    o.set("superbloque", sn); o.set("frames", (int)L.super.size());
    if (!L.atlas.rgba.empty()) {
      const std::string an = base + "_org_" + L.role + "_bordes.png";
      save(an, L.atlas);
      o.set("atlas", an);
    }
    layers.push(o);
  }
  j.set("capas", layers);
  if (!O.shore.rgba.empty()) { save(base + "_org_orilla.png", O.shore); j.set("orilla", base + "_org_orilla.png"); }
  if (!O.inner.empty()) { save(base + "_org_interior.png", strip(O.inner)); j.set("interior", base + "_org_interior.png"); }
  Json rules = Json::array();
  for (size_t ri = 0; ri < O.scatter.size(); ri++) {
    const ScatterRule& r = O.scatter[ri];
    std::vector<Image> vs;
    int cw = 1, ch = 1;
    for (int v = 0; v < r.variants; v++) {
      vs.push_back(scatter_sprite(r.kind, v, p.px, O.seed + ri, r.colors));
      cw = std::max(cw, vs.back().w); ch = std::max(ch, vs.back().h);
    }
    Image s = blank(cw * r.variants, ch);
    for (int v = 0; v < r.variants; v++) blit_over(s, vs[(size_t)v], v * cw, 0);
    const std::string nm = base + "_det_" + std::to_string(ri) + "_" + r.kind + ".png";
    save(nm, s);
    Json o = Json::object();
    o.set("tipo", r.kind); o.set("atlas", nm); o.set("celda_w", cw); o.set("celda_h", ch); o.set("variantes", r.variants);
    Json on = Json::array();
    for (const auto& x : r.on) on.push(x);
    o.set("sobre", on); o.set("densidad", r.density); o.set("cerca", r.near); o.set("radio", r.radius); o.set("agrupacion", r.cluster);
    rules.push(o);
  }
  j.set("detalles", rules);
  std::ofstream f(dir + "/" + base + "_organico.json", std::ios::binary);
  if (!f) throw Error(E_IO, "no se pudo escribir " + dir + "/" + base + "_organico.json");
  f << j.dump(1) << "\n";
}

}  // namespace pm
