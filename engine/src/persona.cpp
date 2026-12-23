// © 2026 Byleem Codex.
#include "persona.hpp"
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdlib>
#include <map>
#include <string>
#include <vector>
#include "mathx.hpp"
#include "palette.hpp"

namespace pm {
namespace {

using Strs = std::vector<std::string>;
struct Opt { const char* id; const char* es; };
struct W { const char* id; double w; };

double clampd(double x, double a, double b) { return std::fmin(std::fmax(x, a), b); }
double lerpd(double a, double b, double t) { return a + (b - a) * t; }
double r3(double x) { return py_round_digits(x, 3); }

// ------------------------------------------------------------------ opciones de enums
const std::vector<Opt> kRoles = {
    {"ninguno", "Ninguno (libre)"}, {"aldeano", "Aldeano"}, {"granjero", "Granjero"}, {"herrero", "Herrero"},
    {"minero", "Minero"}, {"guardia", "Guardia"}, {"mercader", "Mercader"}, {"aventurero", "Aventurero"},
    {"mago", "Mago"}};
const std::vector<Opt> kHair = {
    {"auto", "Según rol/semilla"}, {"bald", "Calvo"}, {"buzz", "Rapado"}, {"short", "Corto"}, {"messy", "Revuelto"},
    {"bob", "Media melena"}, {"long", "Largo"}, {"ponytail", "Coleta"}, {"bun", "Moño"}, {"braids", "Trenzas"},
    {"curly", "Rizado"}, {"mohawk", "Cresta"}, {"pigtails", "Coletas dobles"}};
const std::vector<Opt> kFacial = {
    {"auto", "Según semilla"}, {"none", "Sin vello"}, {"stubble", "Barba de días"}, {"mustache", "Bigote"},
    {"goatee", "Perilla"}, {"beard", "Barba"}, {"long_beard", "Barba larga"}};
const std::vector<Opt> kHat = {
    {"auto", "Según rol/semilla"}, {"none", "Sin sombrero"}, {"cap", "Gorra"}, {"straw", "Sombrero de paja"},
    {"hood", "Capucha"}, {"beret", "Boina"}, {"helmet", "Casco"}, {"miner", "Casco de minero"},
    {"bandana", "Pañuelo"}, {"crown", "Corona"}, {"wizard", "Sombrero de mago"}};
const std::vector<Opt> kTop = {
    {"auto", "Según rol/semilla"}, {"none", "Torso desnudo"}, {"tank", "Camiseta sin mangas"},
    {"shirt_short", "Camisa de manga corta"}, {"shirt_long", "Camisa de manga larga"}, {"tunic", "Túnica"},
    {"vest", "Chaleco"}, {"jacket", "Chaqueta"}, {"coat", "Abrigo largo"}, {"robe", "Túnica larga / hábito"},
    {"dress", "Vestido"}};
const std::vector<Opt> kBottom = {
    {"auto", "Según rol/semilla"}, {"trousers", "Pantalón largo"}, {"shorts", "Pantalón corto"},
    {"skirt", "Falda corta"}, {"long_skirt", "Falda larga"}};
const std::vector<Opt> kFoot = {
    {"auto", "Según rol/semilla"}, {"boots", "Botas"}, {"shoes", "Zapatos"}, {"sandals", "Sandalias"},
    {"bare", "Descalzo"}};
const std::vector<Opt> kCloak = {
    {"auto", "Según rol/semilla"}, {"none", "Sin capa"}, {"short", "Capa corta"}, {"long", "Capa larga"}};
const std::vector<Opt> kAutoYesNo = {{"auto", "Según rol/semilla"}, {"yes", "Sí"}, {"no", "No"}};
const std::vector<Opt> kBag = {
    {"auto", "Según rol/semilla"}, {"none", "Ninguna"}, {"backpack", "Mochila"}, {"satchel", "Bandolera"},
    {"pouch", "Bolsita al cinto"}};
const std::vector<Opt> kHeld = {
    {"auto", "Según rol/semilla"}, {"none", "Nada"}, {"staff", "Bastón"}, {"hoe", "Azada"},
    {"hammer", "Martillo"}, {"pickaxe", "Pico"}, {"spear", "Lanza"}, {"sword", "Espada al cinto"},
    {"torch", "Antorcha"}};
const std::vector<Opt> kScheme = {
    {"auto", "Según rol/semilla"}, {"earth", "Tierra"}, {"analogous", "Análogos"}, {"complement", "Complementarios"},
    {"mono", "Monocromo"}, {"noble", "Noble"}, {"forest", "Bosque"}, {"dark", "Oscuro"}};

// ------------------------------------------------------------------ colores de ropa (rampas generadas)
struct HsvColor { const char* id; const char* es; double h, s, v; };
const std::vector<HsvColor> kCloth = {
    {"c_red", "Rojo", 2, 0.62, 0.66},       {"c_crimson", "Carmesí", 345, 0.66, 0.52}, {"c_orange", "Naranja", 24, 0.70, 0.78},
    {"c_mustard", "Mostaza", 42, 0.70, 0.74}, {"c_yellow", "Amarillo", 52, 0.58, 0.88}, {"c_olive", "Oliva", 72, 0.48, 0.50},
    {"c_green", "Verde", 112, 0.50, 0.58},   {"c_forest", "Verde bosque", 140, 0.52, 0.40}, {"c_teal", "Turquesa", 176, 0.55, 0.55},
    {"c_sky", "Celeste", 200, 0.45, 0.78},   {"c_blue", "Azul", 220, 0.58, 0.68},   {"c_navy", "Azul marino", 228, 0.60, 0.40},
    {"c_purple", "Púrpura", 270, 0.50, 0.60}, {"c_plum", "Ciruela", 305, 0.46, 0.46}, {"c_pink", "Rosa", 335, 0.40, 0.85},
    {"c_cream", "Crema", 44, 0.22, 0.90},    {"c_white", "Blanco roto", 30, 0.06, 0.93}, {"c_grey", "Gris", 250, 0.07, 0.58},
    {"c_charcoal", "Carbón", 255, 0.10, 0.32}, {"c_brown", "Marrón", 24, 0.58, 0.42}, {"c_tan", "Beige", 34, 0.38, 0.72},
    {"c_khaki", "Caqui", 60, 0.36, 0.58},    {"c_leather", "Cuero", 26, 0.62, 0.40}, {"c_maroon", "Granate", 355, 0.62, 0.38}};

void hsv2rgb(double h, double s, double v, int out[3]) {
  h = std::fmod(std::fmod(h, 360.0) + 360.0, 360.0);
  s = clampd(s, 0, 1); v = clampd(v, 0, 1);
  const double c = v * s, hp = h / 60.0, x = c * (1 - std::fabs(std::fmod(hp, 2.0) - 1)), m = v - c;
  double r = 0, g = 0, b = 0;
  if (hp < 1) { r = c; g = x; } else if (hp < 2) { r = x; g = c; } else if (hp < 3) { g = c; b = x; }
  else if (hp < 4) { g = x; b = c; } else if (hp < 5) { r = x; b = c; } else { r = c; b = x; }
  out[0] = (int)std::lround((r + m) * 255); out[1] = (int)std::lround((g + m) * 255); out[2] = (int)std::lround((b + m) * 255);
}
Json ramp_from_hsv(const HsvColor& c) {
  // sombra hacia violeta/azul y frío; luz hacia amarillo cálido (estilo pixel-art)
  const double hs[4] = {c.h - 14, c.h - 4, c.h + 3, c.h + 10};
  const double ss[4] = {c.s + 0.06, c.s + 0.02, c.s - 0.04, c.s - 0.14};
  const double vs[4] = {c.v * 0.52, c.v * 0.78, c.v * 1.0 + 0.04, c.v * 1.0 + 0.26};
  Json a = Json::array();
  for (int i = 0; i < 4; i++) {
    int rgb[3];
    hsv2rgb(hs[i], ss[i], clampd(vs[i], 0.05, 0.97), rgb);
    Rgb col{{rgb[0], rgb[1], rgb[2]}};
    a.push(hex_string(col));
  }
  return a;
}
const HsvColor* cloth_color(const std::string& id) {
  for (const HsvColor& c : kCloth) if (id == c.id) return &c;
  return nullptr;
}
// ramas extra de pelo (tintes) y pieles adicionales
struct HexRamp { const char* id; const char* es; const char* c[4]; };
const std::vector<HexRamp> kHairExtra = {
    {"hair_white", "Blanco", {"#8c8794", "#b8b4c0", "#dcd8e2", "#f6f4fa"}},
    {"hair_dye_blue", "Teñido azul", {"#1f2f5a", "#32508a", "#4f78b8", "#83a6dc"}},
    {"hair_dye_pink", "Teñido rosa", {"#8a3a5c", "#c0587c", "#e07fa0", "#f4a8c0"}},
    {"hair_dye_green", "Teñido verde", {"#1d4a30", "#2f7a48", "#4aa86a", "#7cd49a"}}};
const Strs kHairIds = {"hair_black", "hair_brown", "hair_blond", "hair_red", "hair_grey", "hair_white", "hair_dye_blue",
                       "hair_dye_pink", "hair_dye_green"};
const char* kHairEs[] = {"Negro", "Castaño", "Rubio", "Pelirrojo", "Gris", "Blanco", "Teñido azul", "Teñido rosa", "Teñido verde"};
const char* kSkinEs[] = {"Piel clara", "Piel trigueña", "Piel oscura", "Piel rosada"};

Json ramp_json(const std::string& id) {
  if (const HsvColor* c = cloth_color(id)) return ramp_from_hsv(*c);
  for (const HexRamp& h : kHairExtra) if (id == h.id) {
    Json a = Json::array();
    for (int i = 0; i < 4; i++) a.push(h.c[i]);
    return a;
  }
  return Json(id);   // rampa con nombre
}

// ------------------------------------------------------------------ contraste de valor (estilización de lectura)
Rgb rgb_of(const Json& hex) {
  const std::string s = hex.str();
  const long v = std::strtol(s.c_str() + 1, nullptr, 16);
  return Rgb{{(int)((v >> 16) & 255), (int)((v >> 8) & 255), (int)(v & 255)}};
}
double value_of(const Json& ramp) {   // luminosidad percibida (0..1) del tono base de una rampa
  const Rgb c = rgb_of(ramp.items()[2]);
  auto lin = [](int x) { return std::pow(x / 255.0, 2.2); };
  return std::cbrt(0.2126 * lin(c.v[0]) + 0.7152 * lin(c.v[1]) + 0.0722 * lin(c.v[2]));
}
// Aclara u oscurece la rampa entera hasta que su tono base tenga la luminosidad 'target'.
Json with_value(const Json& ramp, double target) {
  Json cur = ramp;
  for (int it = 0; it < 24; it++) {
    const double v = value_of(cur);
    if (std::fabs(v - target) < 0.025) break;
    Json a = Json::array();
    for (const Json& h : cur.items()) {
      Rgb c = rgb_of(h);
      for (int k = 0; k < 3; k++) {
        const double x = v < target ? c.v[k] + (245 - c.v[k]) * 0.08 : c.v[k] * 0.92;
        c.v[k] = (int)std::lround(clampd(x, 0, 255));
      }
      a.push(hex_string(c));
    }
    cur = a;
  }
  return cur;
}
// Separa 'ramp' de la referencia al menos 'gap' de luminosidad, hacia el lado donde ya estaba (o donde quepa).
Json apart(const Json& ramp, double ref, double gap) {
  if (!ramp.is_array() || ramp.items().size() < 3) return ramp;
  const double v = value_of(ramp);
  if (std::fabs(v - ref) >= gap) return ramp;
  double t = v >= ref ? ref + gap : ref - gap;
  if (t > 0.86) t = ref - gap;
  if (t < 0.34) t = ref + gap;
  return with_value(ramp, t);
}

// ------------------------------------------------------------------ esquema
Json fparam(const char* id, const char* es, double mn, double mx, double st, double df, const char* group) {
  Json o = Json::object();
  o.set("id", id); o.set("label_es", es); o.set("type", "float"); o.set("min", mn); o.set("max", mx); o.set("step", st);
  o.set("default", df); o.set("options", Json::array()); o.set("group", group);
  return o;
}
Json iparam(const char* id, const char* es, int mn, int mx, int df, const char* group) {
  Json o = Json::object();
  o.set("id", id); o.set("label_es", es); o.set("type", "int"); o.set("min", mn); o.set("max", mx); o.set("step", 1);
  o.set("default", df); o.set("options", Json::array()); o.set("group", group);
  return o;
}
Json eparam(const char* id, const char* es, const std::string& df, const std::vector<Opt>& opts, const char* group) {
  Json o = Json::object();
  o.set("id", id); o.set("label_es", es); o.set("type", "enum"); o.set("min", Json()); o.set("max", Json()); o.set("step", Json());
  o.set("default", df);
  Json arr = Json::array();
  for (const Opt& p : opts) { Json q = Json::object(); q.set("id", p.id); q.set("label_es", p.es); arr.push(q); }
  o.set("options", arr); o.set("group", group);
  return o;
}
std::vector<Opt> color_opts(bool with_auto) {
  static std::vector<Opt> v;
  if (v.empty()) {
    v.push_back({"auto", "Según paleta"});
    for (const HsvColor& c : kCloth) v.push_back({c.id, c.es});
  }
  std::vector<Opt> o = v;
  if (!with_auto) o.erase(o.begin());
  return o;
}

Json build_schema() {
  Json s = Json::array();
  // cuerpo
  s.push(iparam("age", "Edad (años)", 4, 85, 30, "cuerpo"));
  s.push(fparam("sex", "Constitución (femenina - masculina)", 0.0, 1.0, 0.01, 0.55, "cuerpo"));
  s.push(fparam("height", "Altura (relativa a su edad)", 0.88, 1.12, 0.01, 1.0, "cuerpo"));
  s.push(fparam("build", "Complexión (delgado - grueso)", 0.0, 1.0, 0.01, 0.4, "cuerpo"));
  s.push(fparam("muscle", "Musculatura", 0.0, 1.0, 0.01, 0.25, "cuerpo"));
  s.push(fparam("belly", "Barriga", 0.0, 1.0, 0.01, 0.0, "cuerpo"));
  s.push(fparam("shoulders", "Anchura de hombros", 0.85, 1.2, 0.01, 1.0, "cuerpo"));
  s.push(fparam("legs", "Largo de piernas", 0.9, 1.1, 0.01, 1.0, "cuerpo"));
  s.push(fparam("stylize", "Estilización (realista - cabezón)", 0.0, 1.0, 0.01, 0.95, "cuerpo"));
  s.push(fparam("posture", "Postura (erguido - encorvado)", 0.0, 1.0, 0.01, 0.1, "cuerpo"));
  s.push(fparam("hand", "Tamaño de manos", 0.85, 1.25, 0.01, 1.0, "cuerpo"));
  s.push(fparam("foot", "Tamaño de pies", 0.85, 1.25, 0.01, 1.0, "cuerpo"));
  s.push(fparam("neck", "Largo del cuello", 0.7, 1.5, 0.01, 1.0, "cuerpo"));
  // estilización de lectura: proporciones compactas para tamaños pequeños (la altura en metros no cambia)
  s.push(eparam("lectura", "Estilización de lectura (tamaño pequeño)", "auto",
                {{"auto", "Automática según el tamaño"}, {"si", "Compacta (32 px)"}, {"media", "Intermedia con detalle (48 px)"}, {"no", "Nunca"}}, "cuerpo"));
  // cara
  {
    std::vector<Opt> sk;
    const char* ids[] = {"skin_1", "skin_2", "skin_3", "skin_4"};
    for (int i = 0; i < 4; i++) sk.push_back({ids[i], kSkinEs[i]});
    s.push(eparam("skin", "Piel", "skin_1", sk, "cara"));
  }
  s.push(fparam("face_width", "Anchura de la cara", 0.9, 1.15, 0.01, 1.0, "cara"));
  s.push(fparam("eye_spacing", "Separación de ojos", 0.85, 1.2, 0.01, 1.0, "cara"));
  s.push(fparam("eye_size", "Tamaño de ojos", 0.9, 1.3, 0.01, 1.0, "cara"));
  s.push(fparam("brows", "Cejas (0 = sin cejas)", 0.0, 1.0, 0.01, 0.5, "cara"));
  s.push(fparam("nose", "Nariz", 0.0, 1.0, 0.01, 0.4, "cara"));
  // pelo
  {
    std::vector<Opt> hc;
    for (size_t i = 0; i < kHairIds.size(); i++) hc.push_back({kHairIds[i].c_str(), kHairEs[i]});
    s.push(eparam("hair", "Color de pelo", "hair_brown", hc, "pelo"));
  }
  s.push(eparam("hair_style", "Peinado", "auto", kHair, "pelo"));
  s.push(eparam("facial_hair", "Vello facial", "auto", kFacial, "pelo"));
  // ropa
  s.push(eparam("role", "Rol (sesga la ropa)", "ninguno", kRoles, "ropa"));
  s.push(iparam("outfit_seed", "Semilla de vestuario", 0, 9999, 0, "ropa"));
  s.push(eparam("palette", "Esquema de color", "auto", kScheme, "ropa"));
  s.push(eparam("top", "Prenda superior", "auto", kTop, "ropa"));
  s.push(eparam("bottom", "Prenda inferior", "auto", kBottom, "ropa"));
  s.push(eparam("footwear", "Calzado", "auto", kFoot, "ropa"));
  s.push(eparam("hat", "Sombrero", "auto", kHat, "ropa"));
  s.push(eparam("cloak", "Capa", "auto", kCloak, "ropa"));
  s.push(eparam("belt", "Cinturón", "auto", kAutoYesNo, "ropa"));
  s.push(eparam("scarf", "Bufanda", "auto", kAutoYesNo, "ropa"));
  s.push(eparam("apron", "Delantal", "auto", kAutoYesNo, "ropa"));
  s.push(eparam("gloves", "Guantes", "auto", kAutoYesNo, "ropa"));
  s.push(eparam("bag", "Bolsa / mochila", "auto", kBag, "accesorios"));
  s.push(eparam("glasses", "Gafas", "auto", kAutoYesNo, "accesorios"));
  s.push(eparam("held", "Objeto en la mano", "auto", kHeld, "accesorios"));
  s.push(eparam("top_color", "Color de la prenda superior", "auto", color_opts(true), "colores"));
  s.push(eparam("bottom_color", "Color de la prenda inferior", "auto", color_opts(true), "colores"));
  s.push(eparam("trim_color", "Color de detalles", "auto", color_opts(true), "colores"));
  s.push(eparam("hat_color", "Color del sombrero", "auto", color_opts(true), "colores"));
  return s;
}

// ------------------------------------------------------------------ elección ponderada
std::string pick(PCG32& rng, const std::vector<W>& ws) {
  double tot = 0;
  for (const W& w : ws) tot += w.w;
  double x = rng.random() * tot;
  for (const W& w : ws) { x -= w.w; if (x < 0) return w.id; }
  return ws.back().id;
}

// ------------------------------------------------------------------ roles: sesgos de vestuario
struct RoleDef {
  const char* id;
  std::vector<W> top, bottom, foot, hat, cloak, bag, held, scheme;
  double belt, scarf, apron, gloves, glasses;
};
const std::vector<RoleDef>& role_defs() {
  static const std::vector<RoleDef> d = {
    {"ninguno",
     {{"shirt_short", 3}, {"shirt_long", 3}, {"tunic", 2}, {"vest", 1.5}, {"jacket", 1.5}, {"dress", 0.8}, {"tank", 0.6}, {"coat", 0.4}},
     {{"trousers", 6}, {"shorts", 1}, {"skirt", 0.8}},
     {{"boots", 3}, {"shoes", 3}, {"sandals", 0.6}, {"bare", 0.3}},
     {{"none", 6}, {"cap", 1}, {"straw", 0.5}, {"beret", 0.4}, {"bandana", 0.5}, {"hood", 0.4}},
     {{"none", 9}, {"short", 0.7}, {"long", 0.3}},
     {{"none", 8}, {"backpack", 1}, {"satchel", 0.8}, {"pouch", 0.5}},
     {{"none", 14}, {"staff", 0.5}, {"torch", 0.3}},
     {{"earth", 3}, {"analogous", 3}, {"complement", 2}, {"mono", 1}, {"forest", 1}, {"dark", 0.7}},
     0.4, 0.15, 0.04, 0.05, 0.06},
    {"aldeano",
     {{"shirt_short", 2}, {"shirt_long", 2.5}, {"tunic", 3}, {"vest", 1.5}, {"dress", 1.0}},
     {{"trousers", 5}, {"shorts", 1}, {"skirt", 0.8}, {"long_skirt", 0.5}},
     {{"shoes", 3}, {"boots", 2}, {"sandals", 1}, {"bare", 0.8}},
     {{"none", 5}, {"straw", 1.2}, {"cap", 1}, {"bandana", 1}, {"hood", 0.4}},
     {{"none", 14}, {"short", 0.5}},
     {{"none", 8}, {"pouch", 1}, {"satchel", 0.5}},
     {{"none", 14}, {"staff", 0.5}},
     {{"earth", 5}, {"analogous", 2}, {"mono", 1}, {"forest", 1}},
     0.3, 0.1, 0.12, 0.0, 0.03},
    {"granjero",
     {{"shirt_long", 3}, {"shirt_short", 2.5}, {"vest", 2.5}, {"tunic", 1}},
     {{"trousers", 7}, {"shorts", 0.5}},
     {{"boots", 4}, {"shoes", 1}},
     {{"straw", 6}, {"cap", 1}, {"bandana", 1}, {"none", 0.6}},
     {{"none", 1}},
     {{"none", 6}, {"satchel", 1}, {"pouch", 0.6}},
     {{"hoe", 5}, {"none", 2}, {"torch", 0.1}},
     {{"earth", 4}, {"forest", 3}, {"analogous", 1.5}},
     0.4, 0.2, 0.0, 0.2, 0.02},
    {"herrero",
     {{"tank", 3}, {"shirt_short", 3}, {"shirt_long", 1}, {"vest", 1}},
     {{"trousers", 1}},
     {{"boots", 1}},
     {{"none", 5}, {"bandana", 2}, {"cap", 1}},
     {{"none", 1}},
     {{"none", 6}, {"pouch", 1}},
     {{"hammer", 6}, {"none", 1}},
     {{"earth", 4}, {"dark", 3}},
     0.8, 0.0, 0.95, 0.8, 0.0},
    {"minero",
     {{"shirt_long", 3}, {"jacket", 2.5}, {"vest", 1.5}},
     {{"trousers", 1}},
     {{"boots", 1}},
     {{"miner", 8}, {"cap", 0.6}},
     {{"none", 1}},
     {{"backpack", 3}, {"none", 3}, {"pouch", 1}},
     {{"pickaxe", 6}, {"torch", 1.5}, {"none", 1}},
     {{"earth", 4}, {"dark", 3}, {"analogous", 1}},
     0.9, 0.2, 0.0, 0.7, 0.02},
    {"guardia",
     {{"jacket", 3}, {"vest", 3}, {"coat", 1.2}, {"tunic", 1.5}},
     {{"trousers", 1}},
     {{"boots", 1}},
     {{"helmet", 6}, {"none", 0.8}, {"cap", 0.5}},
     {{"short", 2}, {"none", 5}, {"long", 0.5}},
     {{"none", 6}, {"pouch", 1}, {"backpack", 0.4}},
     {{"spear", 4}, {"sword", 4}, {"none", 1}},
     {{"complement", 3}, {"dark", 3}, {"mono", 2}, {"noble", 1}},
     1.0, 0.1, 0.0, 0.6, 0.0},
    {"mercader",
     {{"coat", 3}, {"jacket", 2.5}, {"tunic", 2}, {"vest", 2}, {"dress", 0.6}},
     {{"trousers", 5}, {"long_skirt", 0.8}},
     {{"boots", 2.5}, {"shoes", 3}},
     {{"beret", 3}, {"cap", 1}, {"none", 1}, {"straw", 0.4}},
     {{"none", 5}, {"short", 1.5}, {"long", 0.5}},
     {{"satchel", 4}, {"backpack", 1.5}, {"pouch", 1.5}},
     {{"none", 7}, {"staff", 0.8}},
     {{"noble", 4}, {"complement", 3}, {"analogous", 2}},
     0.9, 0.5, 0.0, 0.1, 0.25},
    {"aventurero",
     {{"jacket", 3}, {"shirt_long", 2.5}, {"vest", 2.5}, {"tunic", 1}, {"coat", 0.6}},
     {{"trousers", 7}, {"shorts", 0.6}},
     {{"boots", 6}, {"shoes", 0.5}},
     {{"none", 2.5}, {"cap", 1}, {"hood", 1.3}, {"bandana", 1}, {"straw", 0.5}},
     {{"short", 3}, {"long", 2}, {"none", 2}},
     {{"backpack", 6}, {"satchel", 2}, {"none", 1}},
     {{"sword", 2.5}, {"torch", 1.5}, {"staff", 1.2}, {"none", 3}},
     {{"forest", 3}, {"earth", 3}, {"analogous", 1.5}, {"complement", 1}},
     1.0, 0.5, 0.0, 0.3, 0.03},
    {"mago",
     {{"robe", 8}, {"coat", 1}, {"tunic", 0.6}},
     {{"trousers", 1}},
     {{"shoes", 3}, {"boots", 2}, {"sandals", 1.2}},
     {{"wizard", 7}, {"hood", 1.2}, {"none", 1}},
     {{"long", 3}, {"short", 1.5}, {"none", 2}},
     {{"pouch", 2}, {"none", 5}, {"satchel", 1}},
     {{"staff", 7}, {"torch", 0.5}, {"none", 1}},
     {{"noble", 6}, {"complement", 2}, {"dark", 1.5}, {"mono", 1.5}},
     0.8, 0.3, 0.0, 0.0, 0.1},
  };
  return d;
}
const RoleDef& find_role(const std::string& id) {
  for (const RoleDef& r : role_defs()) if (id == r.id) return r;
  return role_defs()[0];
}
int role_index(const std::string& id) {
  int i = 0;
  for (const Opt& o : kRoles) { if (id == o.id) return i; i++; }
  return 0;
}

// ------------------------------------------------------------------ vestuario resuelto (auto -> concreto)
struct Outfit {
  std::string top, bottom, foot, hat, cloak, bag, held, hair_style, facial;
  bool belt = false, scarf = false, apron = false, gloves = false, glasses = false, open_front = false, short_sleeves = false;
  std::string c_top, c_top2, c_bottom, c_trim, c_shoes, c_hat, c_hat2, c_cloak, c_apron, c_belt, c_bag;
};

std::string P_str(const Json& p, const char* k) { return p.get(k).str(); }
double P_num(const Json& p, const char* k) { return p.get(k).num(); }

std::string yesno(const Json& p, const char* k, PCG32& rng, double prob, bool& out) {
  const std::string v = P_str(p, k);
  if (v == "yes") out = true;
  else if (v == "no") out = false;
  else out = rng.random() < prob;
  return v;
}

Outfit resolve_outfit(const Json& p) {
  Outfit o;
  const std::string role = P_str(p, "role");
  const RoleDef& R = find_role(role);
  const double sex = P_num(p, "sex"), age = P_num(p, "age");
  const bool fem = sex < 0.42, child = age < 13, elder = age > 62;
  PCG32 rng((uint64_t)p.get("outfit_seed").as_int() * 7919ULL + (uint64_t)role_index(role) * 104729ULL + 17,
            fnv1a64("persona_outfit"));
  for (int i = 0; i < 6; i++) rng.next_u32();
  auto sw = [&](std::vector<W> w, const char* id, double mul) {
    for (W& x : w) if (std::string(x.id) == id) x.w *= mul;
    return w;
  };
  // prenda superior
  std::vector<W> tw = R.top;
  if (!fem) tw = sw(tw, "dress", 0.0);
  else tw = sw(tw, "dress", 1.8);
  if (child) { tw = sw(tw, "coat", 0.2); tw = sw(tw, "robe", 0.1); tw = sw(tw, "tank", 0.5); }
  o.top = P_str(p, "top") == "auto" ? pick(rng, tw) : P_str(p, "top");
  // prenda inferior
  std::vector<W> bw = R.bottom;
  if (!fem) { bw = sw(bw, "skirt", 0.05); bw = sw(bw, "long_skirt", 0.05); }
  else { bw = sw(bw, "skirt", 2.5); bw = sw(bw, "long_skirt", 2.0); }
  if (child) bw = sw(bw, "shorts", 2.5);
  o.bottom = P_str(p, "bottom") == "auto" ? pick(rng, bw) : P_str(p, "bottom");
  o.foot = P_str(p, "footwear") == "auto" ? pick(rng, R.foot) : P_str(p, "footwear");
  // sombrero
  if (P_str(p, "hat") == "auto") {
    std::vector<W> hw = R.hat;
    o.hat = pick(rng, hw);
    if (o.hat == "crown" || o.hat == "wizard") { /* ya filtrado por rol */ }
  } else {
    o.hat = P_str(p, "hat");
  }
  o.cloak = P_str(p, "cloak") == "auto" ? pick(rng, R.cloak) : P_str(p, "cloak");
  o.bag = P_str(p, "bag") == "auto" ? pick(rng, R.bag) : P_str(p, "bag");
  o.held = P_str(p, "held") == "auto" ? pick(rng, R.held) : P_str(p, "held");
  if (child && P_str(p, "held") == "auto" && (o.held == "hammer" || o.held == "pickaxe" || o.held == "spear")) o.held = "none";
  yesno(p, "belt", rng, R.belt, o.belt);
  yesno(p, "scarf", rng, R.scarf, o.scarf);
  yesno(p, "apron", rng, R.apron + (role == "aldeano" && fem ? 0.1 : 0.0), o.apron);
  yesno(p, "gloves", rng, R.gloves, o.gloves);
  yesno(p, "glasses", rng, R.glasses + (elder ? 0.12 : 0.0), o.glasses);
  // la robe/vestido ya cubre la parte inferior; la capucha del mago y la capa larga se combinan con túnica larga
  if (o.top == "robe" || o.top == "dress") o.apron = o.apron && o.top == "dress";
  // peinado
  if (P_str(p, "hair_style") == "auto") {
    std::vector<W> hs;
    if (child) hs = {{"short", 3}, {"messy", 2}, {"ponytail", 1.2 * (fem ? 2 : 0.3)}, {"pigtails", fem ? 2.5 : 0.1}, {"bob", fem ? 1.5 : 0.1}, {"buzz", 1}, {"curly", 1}};
    else if (fem) hs = {{"long", 3.5}, {"bob", 2}, {"ponytail", 2.5}, {"bun", 2}, {"braids", 2}, {"curly", 1.5}, {"short", 1.2}, {"pigtails", 0.4}, {"messy", 0.6}, {"mohawk", 0.1}};
    else hs = {{"short", 5}, {"messy", 3}, {"buzz", 2}, {"curly", 1.6}, {"ponytail", 0.8}, {"long", 1.0}, {"bun", 0.4}, {"mohawk", 0.25}, {"bald", elder ? 3.0 : 0.5}, {"braids", 0.2}};
    if (role == "herrero" || role == "minero") hs = sw(hs, "long", 0.4);
    if (role == "mago") { hs = {{"long", 4}, {"short", 1}, {"bald", elder ? 3.0 : 0.2}, {"ponytail", 0.5}}; }
    if (role == "guardia") { hs = {{"short", 5}, {"buzz", 3}, {"ponytail", 1}, {"bun", 0.6}, {"braids", 0.6}}; }
    o.hair_style = pick(rng, hs);
  } else {
    o.hair_style = P_str(p, "hair_style");
  }
  // vello facial
  if (P_str(p, "facial_hair") == "auto") {
    if (sex < 0.55 || age < 16) o.facial = "none";
    else {
      const double pr = clampd(0.15 + 0.3 * (age - 16) / 40.0 + (role == "mago" || role == "herrero" ? 0.25 : 0.0) + (role == "guardia" ? -0.15 : 0.0), 0.0, 0.8);
      if (rng.random() < pr) {
        std::vector<W> fw = {{"stubble", 2}, {"mustache", 1.5}, {"goatee", 1.2}, {"beard", 3}, {"long_beard", elder || role == "mago" ? 2.5 : 0.4}};
        o.facial = pick(rng, fw);
      } else o.facial = "none";
    }
  } else {
    o.facial = P_str(p, "facial_hair");
  }
  o.open_front = rng.random() < 0.7;
  o.short_sleeves = rng.random() < 0.5;
  // ---- paleta
  std::string scheme = P_str(p, "palette");
  if (scheme == "auto") scheme = pick(rng, R.scheme);
  const int NC = (int)kCloth.size();
  auto idx = [&](const char* id) { for (int i = 0; i < NC; i++) if (std::string(kCloth[(size_t)i].id) == id) return i; return 0; };
  // cromáticos ordenados por tono (excluye neutros)
  static const Strs chrom = {"c_red", "c_orange", "c_mustard", "c_yellow", "c_olive", "c_green", "c_teal", "c_sky", "c_blue",
                             "c_purple", "c_plum", "c_pink", "c_crimson", "c_forest", "c_navy", "c_maroon"};
  auto chromat = [&](int i) { const int n = (int)chrom.size(); return chrom[(size_t)(((i % n) + n) % n)]; };
  auto neutral = [&](const Strs& s) { return s[(size_t)(rng.random() * (double)s.size())]; };
  (void)idx;
  std::string top, bottom, trim, hat, cloak, shoes;
  const std::string tc = P_str(p, "top_color"), bc = P_str(p, "bottom_color"), xc = P_str(p, "trim_color"), hc = P_str(p, "hat_color");
  int base = (int)(rng.random() * (double)chrom.size());
  if (scheme == "earth") {
    top = neutral({"c_tan", "c_cream", "c_olive", "c_mustard", "c_brown", "c_khaki", "c_orange", "c_forest", "c_red"});
    bottom = neutral({"c_brown", "c_leather", "c_khaki", "c_charcoal", "c_olive", "c_navy"});
    trim = neutral({"c_leather", "c_mustard", "c_cream", "c_maroon"});
    hat = neutral({"c_tan", "c_brown", "c_mustard", "c_olive"});
    cloak = neutral({"c_brown", "c_forest", "c_maroon", "c_olive"});
  } else if (scheme == "forest") {
    top = neutral({"c_green", "c_olive", "c_forest", "c_teal", "c_khaki"});
    bottom = neutral({"c_brown", "c_leather", "c_charcoal", "c_forest"});
    trim = neutral({"c_tan", "c_mustard", "c_leather"});
    hat = neutral({"c_forest", "c_olive", "c_brown"});
    cloak = neutral({"c_forest", "c_olive", "c_teal"});
  } else if (scheme == "dark") {
    top = neutral({"c_charcoal", "c_navy", "c_maroon", "c_brown", "c_plum", "c_grey"});
    bottom = neutral({"c_charcoal", "c_brown", "c_navy"});
    trim = neutral({"c_mustard", "c_grey", "c_red", "c_cream"});
    hat = neutral({"c_charcoal", "c_maroon", "c_navy"});
    cloak = neutral({"c_charcoal", "c_navy", "c_maroon", "c_plum"});
  } else if (scheme == "noble") {
    top = neutral({"c_purple", "c_crimson", "c_blue", "c_teal", "c_plum", "c_forest", "c_maroon"});
    bottom = neutral({"c_charcoal", "c_navy", "c_brown", "c_plum"});
    trim = neutral({"c_mustard", "c_yellow", "c_cream"});
    hat = top;
    cloak = neutral({"c_navy", "c_crimson", "c_purple", "c_forest"});
  } else if (scheme == "mono") {
    top = chromat(base);
    bottom = neutral({"c_charcoal", "c_brown", "c_navy", "c_grey"});
    trim = neutral({"c_cream", "c_tan", "c_grey"});
    hat = top;
    cloak = top;
  } else if (scheme == "complement") {
    top = chromat(base);
    const std::string comp = chromat(base + (int)chrom.size() / 2);
    bottom = neutral({"c_brown", "c_charcoal", "c_navy", "c_khaki", "c_leather"});
    trim = comp;
    hat = neutral({comp, top, "c_brown"});
    cloak = comp;
  } else {   // analogous
    top = chromat(base);
    bottom = neutral({"c_brown", "c_charcoal", "c_navy", "c_khaki", "c_tan"});
    trim = chromat(base + 2);
    hat = chromat(base + 1);
    cloak = chromat(base + 3);
  }
  if (role == "mago" && scheme != "noble" && o.hat == "wizard") hat = top;
  shoes = neutral({"c_leather", "c_brown", "c_charcoal", "c_leather", "c_tan"});
  o.c_top = tc == "auto" ? top : tc;
  o.c_bottom = bc == "auto" ? bottom : bc;
  o.c_trim = xc == "auto" ? trim : xc;
  o.c_hat = hc == "auto" ? hat : hc;
  o.c_hat2 = o.c_trim;
  o.c_cloak = cloak;
  o.c_shoes = shoes;
  o.c_belt = (rng.random() < 0.5) ? "c_leather" : "c_brown";
  o.c_bag = neutral({"c_leather", "c_brown", "c_tan", "c_khaki"});
  o.c_apron = (role == "herrero") ? "c_leather" : neutral({"c_cream", "c_tan", "c_white", "c_leather"});
  // camisa de abajo (chaleco/chaqueta): otro color; la camisa interior armoniza con el pantalón o el detalle
  o.c_top2 = neutral({"c_cream", "c_white", "c_tan", o.c_trim.c_str(), "c_grey"});
  if (o.top == "tank") o.c_top2 = o.c_top;
  // los cascos / pañuelos / coronas usan materiales propios
  if (o.hat == "helmet" || o.hat == "miner") o.c_hat = (hc == "auto") ? "metal" : hc;
  if (o.hat == "crown") o.c_hat = "gold";
  if (o.hat == "hood") o.c_hat = (hc == "auto") ? cloak : hc;
  // guardia: casco metálico y color de uniforme consistente
  if (role == "guardia" && o.hat != "helmet" && hc == "auto") o.c_hat = top;
  return o;
}


// ------------------------------------------------------------------ constructor de geometría (metros -> unidades)
constexpr double kU = 0.47;   // unidades del motor por metro (1,75 m ~ 0,82 u)

double rd(double x) { return py_round_digits(x, 5); }

struct Builder {
  Json bones = Json::object(), parts = Json::array(), mats = Json::object(), details = Json::array();
  int cnt = 0;
  Json V(double x, double y, double z) const { return Json::vec3(rd(x * kU), rd(y * kU), rd(z * kU)); }
  std::string nm(const char* base) { return std::string(base) + "_" + std::to_string(cnt++); }
  void mat(const std::string& name, const std::string& ramp_id) { mats.set(name, ramp_json(ramp_id)); }
  void bone(const std::string& name, const std::string& parent, double x, double y, double z, double rx = 0, double ry = 0, double rz = 0) {
    Json o = Json::object();
    if (parent.empty()) o.set("parent", Json()); else o.set("parent", parent);
    if (!parent.empty()) o.set("pos", V(x, y, z));
    if (rx != 0 || ry != 0 || rz != 0) o.set("rot", Json::vec3(rx, ry, rz));
    bones.set(name, o);
  }
  // detalle de píxel: punto del hueso (m), normal, materiales sobre los que pinta, píxeles {dx, dy, nivel}
  void det(const std::string& b, double x, double y, double z, double nx, double ny, double nz, const Strs& on,
           const std::vector<std::array<int, 3>>& px, const char* paint = nullptr, bool face = false) {
    Json o = Json::object();
    o.set("bone", b); o.set("p", V(x, y, z)); o.set("n", Json::vec3(nx, ny, nz));
    Json a = Json::array();
    for (const std::string& s : on) a.push(s);
    o.set("on", a);
    Json q = Json::array();
    for (const auto& t : px) {
      Json e = Json::array();
      for (int k = 0; k < 3; k++) e.push((int64_t)t[(size_t)k]);
      q.push(e);
    }
    o.set("px", q);
    if (paint) o.set("mat", paint);
    if (face) o.set("face", true);
    details.push(o);
  }
  void ell(const char* n, const std::string& b, double cx, double cy, double cz, double rx, double ry, double rz, const std::string& m) {
    Json o = Json::object();
    o.set("name", nm(n)); o.set("bone", b); o.set("shape", "ellipsoid"); o.set("pos", V(cx, cy, cz));
    o.set("size", V(rx, ry, rz)); o.set("material", m);
    parts.push(o);
  }
  void ellr(const char* n, const std::string& b, double cx, double cy, double cz, double rx, double ry, double rz,
            double ax, double ay, double az, const std::string& m) {
    Json o = Json::object();
    o.set("name", nm(n)); o.set("bone", b); o.set("shape", "ellipsoid"); o.set("pos", V(cx, cy, cz));
    o.set("size", V(rx, ry, rz)); o.set("rot", Json::vec3(ax, ay, az)); o.set("material", m);
    parts.push(o);
  }
  void taper(const char* n, const std::string& b, double ax, double ay, double az, double bx, double by, double bz,
             double r0, double r1, const std::string& m) {
    if (std::fabs(ax - bx) + std::fabs(ay - by) + std::fabs(az - bz) < 1e-5) { ell(n, b, ax, ay, az, r0, r0, r0, m); return; }
    Json o = Json::object();
    o.set("name", nm(n)); o.set("bone", b); o.set("shape", "taper"); o.set("from", V(ax, ay, az)); o.set("to", V(bx, by, bz));
    o.set("radius", rd(r0 * kU)); o.set("radius2", rd(r1 * kU)); o.set("material", m);
    parts.push(o);
  }
  // tronco elíptico: radios r0/r1 en x; sz = razón profundidad/anchura
  void frus(const char* n, const std::string& b, double ax, double ay, double az, double bx, double by, double bz,
            double r0, double r1, double sz, const std::string& m) {
    Json o = Json::object();
    o.set("name", nm(n)); o.set("bone", b); o.set("shape", "frustum"); o.set("from", V(ax, ay, az)); o.set("to", V(bx, by, bz));
    o.set("radius", rd(r0 * kU)); o.set("radius2", rd(r1 * kU));
    Json sc = Json::array(); sc.push(1.0); sc.push(rd(sz)); o.set("scale", sc);
    o.set("material", m);
    parts.push(o);
  }
  void box(const char* n, const std::string& b, double cx, double cy, double cz, double hx, double hy, double hz, double round,
           const std::string& m, double ax = 0, double ay = 0, double az = 0) {
    Json o = Json::object();
    o.set("name", nm(n)); o.set("bone", b); o.set("shape", "box"); o.set("pos", V(cx, cy, cz)); o.set("size", V(hx, hy, hz));
    if (round > 0) o.set("round", rd(round * kU));
    if (ax != 0 || ay != 0 || az != 0) o.set("rot", Json::vec3(ax, ay, az));
    o.set("material", m);
    parts.push(o);
  }
};

// Extremidad cónica por tramos (estaciones t -> radio) sobre un hueso: a->b en coords del hueso.
struct Limb {
  std::string bone;
  double a[3], b[3];
  std::vector<std::pair<double, double>> st;   // (t, radio)
  double radius_at(double t) const {
    if (t <= st.front().first) return st.front().second;
    for (size_t i = 1; i < st.size(); i++)
      if (t <= st[i].first) {
        const double u = (t - st[i - 1].first) / std::fmax(1e-9, st[i].first - st[i - 1].first);
        return lerpd(st[i - 1].second, st[i].second, u);
      }
    return st.back().second;
  }
  void at(double t, double o[3]) const { for (int i = 0; i < 3; i++) o[i] = lerpd(a[i], b[i], t); }
  void emit(Builder& B, const char* name, double t0, double t1, double infl, const std::string& m) const {
    std::vector<double> ts = {t0};
    for (const auto& s : st) if (s.first > t0 + 1e-6 && s.first < t1 - 1e-6) ts.push_back(s.first);
    ts.push_back(t1);
    for (size_t i = 1; i < ts.size(); i++) {
      double p[3], q[3];
      at(ts[i - 1], p); at(ts[i], q);
      B.taper(name, bone, p[0], p[1], p[2], q[0], q[1], q[2], radius_at(ts[i - 1]) + infl, radius_at(ts[i]) + infl, m);
    }
  }
};

double table_lin(const double* xs, const double* ys, int n, double x) {
  if (x <= xs[0]) return ys[0];
  for (int i = 1; i < n; i++)
    if (x <= xs[i]) return lerpd(ys[i - 1], ys[i], (x - xs[i - 1]) / (xs[i] - xs[i - 1]));
  return ys[n - 1];
}

}  // namespace

const Json& persona_schema() {
  static const Json s = build_schema();
  return s;
}

// ------------------------------------------------------------------ muestreo
namespace {
double gauss(PCG32& r) { return (r.random() + r.random() + r.random() - 1.5) / 0.5; }
}  // namespace

Json persona_sample(PCG32& rng) {
  Json p = Json::object();
  for (const Json& s : persona_schema().items()) p.set(s.get("id").str(), s.get("default"));
  // rol y demografía (correlacionados)
  const std::string role = pick(rng, {{"ninguno", 3}, {"aldeano", 2}, {"granjero", 1}, {"herrero", 0.9}, {"minero", 0.9},
                                       {"guardia", 1}, {"mercader", 1}, {"aventurero", 1.2}, {"mago", 0.8}});
  double age;
  {
    const double u = rng.random();
    if (u < 0.10) age = rng.uniform(5, 12);
    else if (u < 0.22) age = rng.uniform(13, 19);
    else if (u < 0.78) age = rng.uniform(20, 55);
    else age = rng.uniform(56, 82);
    if (role == "guardia" || role == "minero" || role == "herrero") { if (age < 20) age = rng.uniform(20, 45); if (age > 60) age -= 18; }
    if (role == "mago" && age < 28) age = rng.uniform(30, 75);
    if (role == "mercader" && age < 22) age += 14;
  }
  const double mscale = (role == "herrero" || role == "minero" || role == "guardia") ? 0.82 : (role == "mago" ? 0.55 : 0.5);
  double sex;
  if (rng.random() < mscale) sex = clampd(0.84 + 0.1 * gauss(rng), 0.55, 1.0);
  else sex = clampd(0.14 + 0.1 * gauss(rng), 0.0, 0.45);
  if (rng.random() < 0.06) sex = rng.uniform(0.3, 0.7);   // constitución intermedia
  const double adult = clampd((age - 14) / 6.0, 0.0, 1.0);
  const double elder = clampd((age - 50) / 25.0, 0.0, 1.0);
  const double burly = (role == "herrero" ? 0.4 : (role == "minero" ? 0.25 : (role == "guardia" ? 0.2 : 0.0)));
  double build = clampd(0.38 + 0.18 * gauss(rng) + 0.10 * elder + 0.1 * burly, 0.0, 1.0);
  double muscle = clampd((0.12 + 0.30 * sex) * adult + 0.25 * burly + 0.12 * gauss(rng) - 0.2 * elder, 0.0, 1.0);
  if (age < 14) { muscle *= 0.2; build = clampd(build - 0.1, 0.0, 1.0); }
  double belly = 0.0;
  if (rng.random() < 0.15 + 0.45 * elder + 0.35 * build * adult) belly = clampd(0.15 + 0.35 * build + 0.2 * elder + 0.2 * rng.random(), 0.0, 1.0);
  if (age < 14) belly = 0.0;
  p.set("age", (int64_t)py_round_int(age));
  p.set("sex", r3(sex));
  p.set("height", r3(clampd(1.0 + 0.04 * gauss(rng), 0.9, 1.1)));
  p.set("build", r3(build));
  p.set("muscle", r3(muscle));
  p.set("belly", r3(belly));
  p.set("shoulders", r3(clampd(1.0 + 0.05 * gauss(rng) + 0.1 * (muscle - 0.3), 0.88, 1.18)));
  p.set("legs", r3(clampd(1.0 + 0.03 * gauss(rng), 0.92, 1.08)));
  p.set("stylize", r3(clampd(0.95 + 0.04 * gauss(rng), 0.8, 1.0)));
  p.set("posture", r3(clampd(0.08 + 0.55 * elder * rng.random() + 0.1 * rng.random(), 0.0, 1.0)));
  p.set("hand", r3(clampd(1.0 + 0.07 * gauss(rng), 0.88, 1.2)));
  p.set("foot", r3(clampd(1.0 + 0.07 * gauss(rng), 0.88, 1.2)));
  p.set("neck", r3(clampd(1.0 + 0.12 * gauss(rng), 0.75, 1.4)));
  p.set("skin", rng.choice(family("skin")));
  p.set("face_width", r3(clampd(1.0 + 0.04 * gauss(rng), 0.92, 1.12)));
  p.set("eye_spacing", r3(clampd(1.0 + 0.06 * gauss(rng), 0.88, 1.15)));
  p.set("eye_size", r3(clampd(1.0 + 0.08 * gauss(rng), 0.92, 1.25)));
  p.set("brows", r3(rng.random() < 0.8 ? rng.uniform(0.3, 0.9) : 0.0));
  p.set("nose", r3(clampd(0.4 + 0.2 * gauss(rng), 0.1, 0.9)));
  {
    std::string hc;
    const double u = rng.random();
    if (age > 62 && u < 0.55) hc = u < 0.30 ? "hair_grey" : "hair_white";
    else if (age < 13) hc = pick(rng, {{"hair_black", 3}, {"hair_brown", 4}, {"hair_blond", 2.5}, {"hair_red", 0.8}});
    else hc = pick(rng, {{"hair_black", 3.2}, {"hair_brown", 3.6}, {"hair_blond", 1.6}, {"hair_red", 0.7}, {"hair_grey", 0.3},
                         {"hair_white", 0.15}, {"hair_dye_blue", 0.12}, {"hair_dye_pink", 0.12}, {"hair_dye_green", 0.08}});
    p.set("hair", hc);
  }
  p.set("role", role);
  p.set("outfit_seed", (int64_t)(rng.random() * 10000.0));
  return p;
}

// ------------------------------------------------------------------ equipamiento
namespace {
// armas y herramientas en el espacio del hueso de objeto: origen = puño, +y = mango/hoja, +z = filo
void add_main_item(Builder& B, const std::string& id, const std::string& tier, const std::string& hand_mat) {
  const std::string hb = "item_r";
  // puño cerrado alrededor del mango: el mango sale por arriba y por abajo, los dedos pasan por delante
  B.ell("eq_fist", hb, 0, -0.004, 0.004, 0.048, 0.046, 0.054, hand_mat);
  B.mat("eq_metal", "metal");
  B.mats.set("eq_metal", persona_material_ramp(tier));
  B.mats.set("eq_wood", persona_material_ramp("wood"));
  B.mat("eq_grip", "c_leather");
  B.mat("eq_guard", "gold");
  auto handle = [&](double y0, double y1) { B.taper("eq_handle", hb, 0, y0, 0, 0, y1, 0, 0.036, 0.036, "eq_wood"); };
  // tamaños pensados para 24 px/m: mango de 2 px, hoja de 3 px con nervio claro, cabezas de 4-6 px
  auto shine = [&](double y0, double y1, int n, double z) {
    for (int i = 0; i < n; i++) B.det(hb, 0, y0 + (y1 - y0) * i / std::max(1, n - 1), z, 0, 0, 0, {"eq_metal"}, {{0, 0, 2}});
  };
  if (id == "sword") {
    B.taper("eq_grip", hb, 0, -0.10, 0, 0, 0.08, 0, 0.034, 0.034, "eq_grip");
    B.ell("eq_pommel", hb, 0, -0.13, 0, 0.050, 0.050, 0.050, "eq_guard");
    B.box("eq_cross", hb, 0, 0.10, 0, 0.060, 0.032, 0.140, 0.012, "eq_guard");
    B.box("eq_blade", hb, 0, 0.41, 0, 0.038, 0.29, 0.056, 0.012, "eq_metal");
    B.taper("eq_tip", hb, 0, 0.69, 0, 0, 0.84, 0, 0.052, 0.008, "eq_metal");
    shine(0.20, 0.76, 9, 0.0);
  } else if (id == "pickaxe") {
    handle(-0.14, 0.52);
    B.taper("eq_pick", hb, 0, 0.56, 0, 0, 0.46, 0.30, 0.068, 0.022, "eq_metal");
    B.taper("eq_pick", hb, 0, 0.56, 0, 0, 0.46, -0.26, 0.068, 0.022, "eq_metal");
    B.ell("eq_eye", hb, 0, 0.56, 0, 0.066, 0.076, 0.076, "eq_metal");
    shine(0.56, 0.62, 3, 0.02);
  } else if (id == "axe") {
    handle(-0.14, 0.54);
    B.box("eq_axe", hb, 0, 0.43, 0.085, 0.038, 0.085, 0.085, 0.014, "eq_metal");
    B.box("eq_axe_edge", hb, 0, 0.43, 0.180, 0.034, 0.150, 0.036, 0.022, "eq_metal");
    B.ell("eq_axe_back", hb, 0, 0.43, -0.055, 0.048, 0.060, 0.060, "eq_metal");
    shine(0.32, 0.54, 4, 0.20);
  } else if (id == "hammer") {
    handle(-0.12, 0.38);
    B.box("eq_head", hb, 0, 0.43, 0, 0.085, 0.095, 0.160, 0.022, "eq_metal");
    shine(0.47, 0.49, 2, 0.08);
  } else if (id == "staff") {
    handle(-0.55, 0.62);
    B.ell("eq_orb", hb, 0, 0.71, 0, 0.082, 0.090, 0.082, "eq_metal");
    B.taper("eq_claw", hb, 0, 0.58, 0.02, 0, 0.66, 0.085, 0.032, 0.018, "eq_wood");
    B.taper("eq_claw", hb, 0, 0.58, -0.02, 0, 0.66, -0.085, 0.032, 0.018, "eq_wood");
    shine(0.73, 0.75, 1, 0.05);
  } else if (id == "torch") {
    handle(-0.12, 0.28);
    B.mat("eq_fire", "c_orange");
    B.ell("eq_wrap", hb, 0, 0.29, 0, 0.055, 0.055, 0.055, "eq_grip");
    B.ell("eq_fire", hb, 0, 0.40, 0, 0.080, 0.110, 0.080, "eq_fire");
    B.taper("eq_fire_tip", hb, 0, 0.44, 0, 0, 0.60, -0.02, 0.050, 0.006, "gold");
    B.ell("eq_fire_core", hb, 0, 0.38, 0.042, 0.040, 0.062, 0.044, "gold");
  } else if (id == "hoe") {
    handle(-0.45, 0.62);
    B.taper("eq_neck", hb, 0, 0.62, 0, 0, 0.62, 0.15, 0.040, 0.036, "eq_metal");
    B.box("eq_blade", hb, 0, 0.55, 0.17, 0.105, 0.082, 0.030, 0.010, "eq_metal");
  } else if (id == "spear") {
    handle(-0.55, 0.68);
    B.taper("eq_tip", hb, 0, 0.68, 0, 0, 0.78, 0, 0.032, 0.072, "eq_metal");
    B.taper("eq_tip2", hb, 0, 0.78, 0, 0, 0.96, 0, 0.072, 0.006, "eq_metal");
    B.ell("eq_band", hb, 0, 0.66, 0, 0.050, 0.040, 0.050, "eq_grip");
    shine(0.76, 0.90, 4, 0.0);
  }
}
// escudos en el espacio del hueso de la mano izquierda: +z = cara exterior
void add_off_item(Builder& B, const std::string& id, const std::string& tier, const std::string& paint, const std::string& hand_mat,
                  double FA, double hand_c) {
  const std::string hb = "item_l";
  // correa en el antebrazo, asa interior y puño que la agarra
  B.mat("eq_strap", "c_leather");
  B.taper("eq_strap", "forearm_l", 0, -FA * 0.52, 0, 0, -FA * 0.70, 0, 0.042, 0.042, "eq_strap");
  B.taper("eq_handle_l", "forearm_l", 0, -FA - hand_c, -0.075, 0, -FA - hand_c, 0.075, 0.018, 0.018, "eq_strap");
  B.ell("eq_fist_l", "forearm_l", 0, -FA - hand_c, 0.004, 0.044, 0.050, 0.048, hand_mat);
  B.mat("eq_metal2", "metal");
  B.mats.set("eq_metal2", persona_material_ramp(tier));
  B.mats.set("eq_wood2", persona_material_ramp("wood"));
  {   // cara pintada con luminosidad suficiente para distinguirse de la armadura y la ropa
    const Json ramp = ramp_json(paint);
    B.mats.set("eq_paint", ramp.is_array() ? with_value(ramp, std::max(0.48, value_of(ramp))) : ramp);
  }
  B.mat("eq_emblem", "gold");
  // remaches claros en el borde y brillo del emblema (anclados al escudo: no parpadean)
  auto stud = [&](double x, double y, double z) { B.det(hb, x, y, z, 0, 0, 1, {"eq_metal2", "eq_emblem"}, {{0, 0, 2}}); };
  if (id == "shield_round") {
    B.ell("eq_rim", hb, 0, 0.024, 0.065, 0.262, 0.262, 0.036, "eq_metal2");
    B.ell("eq_face", hb, 0, 0.024, 0.090, 0.205, 0.205, 0.034, "eq_paint");
    B.box("eq_plank", hb, 0, 0.024, 0.118, 0.036, 0.190, 0.008, 0.004, "eq_wood2");
    B.ell("eq_boss", hb, 0, 0.024, 0.128, 0.086, 0.086, 0.052, "eq_emblem");
    for (int i = 0; i < 4; i++) stud((i % 2 ? 1 : -1) * 0.165, 0.024 + (i / 2 ? 1 : -1) * 0.165, 0.10);
    stud(-0.03, 0.055, 0.185);
  } else if (id == "shield_heater") {
    B.box("eq_rim", hb, 0, 0.106, 0.065, 0.225, 0.157, 0.028, 0.021, "eq_metal2");
    B.frus("eq_rim", hb, 0, 0.0, 0.065, 0, -0.310, 0.065, 0.225, 0.030, 0.13, "eq_metal2");
    B.box("eq_face", hb, 0, 0.100, 0.092, 0.180, 0.118, 0.019, 0.014, "eq_paint");
    B.frus("eq_face", hb, 0, 0.005, 0.092, 0, -0.250, 0.092, 0.180, 0.018, 0.11, "eq_paint");
    B.box("eq_cross", hb, 0, 0.030, 0.118, 0.040, 0.170, 0.010, 0.006, "eq_emblem");
    B.box("eq_cross", hb, 0, 0.100, 0.118, 0.140, 0.040, 0.010, 0.006, "eq_emblem");
    for (int sg : {1, -1}) stud(sg * 0.19, 0.22, 0.10);
    stud(0.0, 0.10, 0.135);
  } else if (id == "shield_tower") {
    B.box("eq_rim", hb, 0, -0.024, 0.065, 0.225, 0.390, 0.030, 0.047, "eq_metal2");
    B.box("eq_face", hb, 0, -0.024, 0.096, 0.180, 0.345, 0.019, 0.035, "eq_paint");
    B.ell("eq_boss", hb, 0, 0, 0.125, 0.090, 0.105, 0.052, "eq_emblem");
    B.box("eq_band", hb, 0, 0.224, 0.118, 0.180, 0.032, 0.009, 0.005, "eq_metal2");
    B.box("eq_band", hb, 0, -0.248, 0.118, 0.180, 0.032, 0.009, 0.005, "eq_metal2");
    for (int i = 0; i < 4; i++) stud((i % 2 ? 1 : -1) * 0.16, (i / 2 ? 0.224 : -0.248), 0.135);
    stud(-0.03, 0.04, 0.18);
  }
}
}  // namespace

Json persona_material_ramp(const std::string& m) {
  static const std::map<std::string, std::array<const char*, 4>> t = {
      {"wood", {"#4a2c1c", "#6e4428", "#94623a", "#bc8a54"}},
      {"iron", {"#34343e", "#565664", "#82828e", "#b0b0ba"}},
      {"steel", {"#333d58", "#53627e", "#7e90ac", "#c0d0e4"}},
      {"gold", {"#7a4a14", "#b87c1e", "#e8b432", "#fce478"}}};
  auto it = t.find(m);
  if (it == t.end()) it = t.find("iron");
  Json a = Json::array();
  for (const char* c : it->second) a.push(c);
  return a;
}

PersonaEquip persona_default_loadout(const Json& p) {
  const Outfit O = resolve_outfit(p);
  const std::string role = P_str(p, "role");
  PersonaEquip e;
  e.main_hand = O.held == "none" ? "" : O.held;
  e.head = O.hat == "none" ? "" : O.hat;
  e.back = O.cloak != "none" ? "cape" : (O.bag == "backpack" ? "backpack" : "");
  if (role == "guardia") { e.off_hand = "shield_heater"; e.body = "chain"; }
  static const char* tiers[] = {"iron", "iron", "steel", "steel", "gold"};
  PCG32 rng((uint64_t)p.get("outfit_seed").as_int() * 131ULL + 7, fnv1a64("persona_tier"));
  for (int i = 0; i < 4; i++) rng.next_u32();
  e.material = tiers[rng.next_u32() % 5];
  if (role == "granjero" || role == "minero" || role == "herrero") e.material = "iron";
  return e;
}

// ------------------------------------------------------------------ construcción del asset
static Json persona_build_impl(const Json& p, const PersonaEquip* eq);
Json persona_build(const Json& p) { return persona_build_impl(p, nullptr); }
Json persona_build_equipped(const Json& p, const PersonaEquip& eq) {
  Json q = p;
  q.set("lectura", "media");
  return persona_build_impl(q, &eq);
}
static Json persona_build_impl(const Json& p, const PersonaEquip* eq) {
  Outfit O = resolve_outfit(p);
  const bool full = eq != nullptr;
  if (full) {   // el cuerpo base va sin sombrero, capa, mochila ni objeto: todo eso son capas
    const std::string natural = O.hat;
    O.hat = eq->head.empty() ? "none" : eq->head;
    O.cloak = eq->back == "cape" ? "long" : "none";
    if (O.bag == "backpack") O.bag = "none";
    if (eq->back == "backpack") O.bag = "backpack";
    O.held = "none";
    if (O.hat != natural) {
      if (O.hat == "helmet" || O.hat == "miner") O.c_hat = "metal";
      else if (O.hat == "crown") O.c_hat = "gold";
      else if (O.hat == "hood") O.c_hat = O.c_cloak;
      else if (O.hat == "straw") O.c_hat = "c_tan";
      else if (O.c_hat == "metal" || O.c_hat == "gold") O.c_hat = O.c_trim;
    }
  }
  const double age = P_num(p, "age"), sex = P_num(p, "sex"), hgt = P_num(p, "height"), build = P_num(p, "build");
  const double muscle = P_num(p, "muscle"), belly = P_num(p, "belly"), shf = P_num(p, "shoulders"), legf = P_num(p, "legs");
  const double st = P_num(p, "stylize"), posture = P_num(p, "posture"), handf = P_num(p, "hand"), footf = P_num(p, "foot");
  const double neckf = P_num(p, "neck"), facew = P_num(p, "face_width"), eyesp = P_num(p, "eye_spacing");
  const double eyesz = P_num(p, "eye_size"), brows = P_num(p, "brows"), nosef = P_num(p, "nose");
  const std::string role = P_str(p, "role");
  const bool ch = P_str(p, "lectura") == "si";   // proporciones compactas de lectura (32 px o menos)
  const bool md = P_str(p, "lectura") == "media";   // base 48 px: ~3,7 cabezas y detalle a píxel
  const bool rd_ = ch || md;                        // cualquier variante de lectura

  // ---- proporciones (metros)
  static const double ages[] = {4, 6, 8, 10, 12, 14, 16, 18};
  static const double grow[] = {0.62, 0.69, 0.75, 0.81, 0.88, 0.94, 0.98, 1.0};
  static const double headr[] = {5.4, 5.9, 6.4, 6.8, 7.1, 7.3, 7.4, 7.5};
  const double growth = table_lin(ages, grow, 8, age);
  const double Rreal = table_lin(ages, headr, 8, age);
  const double mat_t = clampd((age - 4.0) / 14.0, 0.0, 1.0);
  const double elder = clampd((age - 55.0) / 30.0, 0.0, 1.0);
  const double adult_h = lerpd(1.62, 1.77, sex) * hgt;
  const double Ht = adult_h * growth * (1.0 - 0.035 * elder);
  const double R = Rreal * (1.0 - 0.5 * st);
  const double Hh = ch ? Ht / lerpd(2.8, 3.15, mat_t) : (md ? Ht / lerpd(3.1, 3.7, mat_t) : Ht / R);
  const double k = Ht / 1.75;
  const double kw = std::pow(k, 0.85);
  const double wb = 0.86 + 0.34 * build + 0.05 * belly;
  const double wm = 1.0 + 0.10 * muscle;
  const double y_hb = Ht - Hh;                                   // base de la cabeza (barbilla)
  const double sy = y_hb - (ch ? 0.27 : (md ? 0.20 * neckf : 0.50 * neckf)) * Hh;       // articulación del hombro
  const double lr = (ch ? lerpd(0.47, 0.50, mat_t) : (md ? lerpd(0.50, 0.55, mat_t) : lerpd(0.575, 0.65, mat_t))) * legf;
  const double hip_y = lr * sy;
  const double T = sy - hip_y;
  const double waist_y = hip_y + 0.42 * T;
  const double cy_ = sy - 0.30 * T;
  double ah = 0.075 * std::sqrt(k);
  double legL = hip_y - ah;
  double L1 = 0.495 * legL, L2 = 0.505 * legL;
  double sh_x = lerpd(0.165, 0.195, sex) * shf * wm * kw;
  double ch_hw = lerpd(0.130, 0.158, sex) * wb * wm * kw;
  double ch_hz = lerpd(0.100, 0.112, sex) * (0.88 + 0.12 * wb) * kw * (1.0 + 0.05 * muscle);
  double wa_hw = lerpd(0.114, 0.140, sex) * std::pow(wb, 1.15) * kw * (1.0 + 0.06 * elder) * (1.0 + 0.10 * belly);
  double wa_hz = lerpd(0.086, 0.098, sex) * (0.85 + 0.15 * wb) * kw * (1.0 + 0.25 * belly);
  double hi_hw = lerpd(0.170, 0.156, sex) * wb * kw;
  double hi_hz = 0.108 * (0.88 + 0.12 * wb) * kw;
  double hx = hi_hw * 0.58;
  double lw = std::sqrt(wb) * kw;
  double thigh_r = lerpd(0.092, 0.084, sex) * lw * (1.0 + 0.07 * muscle);
  double knee_r = 0.056 * lw, calf_r = 0.059 * lw * (1.0 + 0.05 * muscle), ankle_r = 0.036 * std::sqrt(lw) * std::pow(k, 0.4);
  double lwa = std::sqrt(wb) * kw * (1.0 + 0.18 * muscle);
  double uar = lerpd(0.047, 0.053, sex) * lwa, elb_r = 0.040 * lwa, fa_r = 0.042 * lwa, wr_r = 0.028 * std::sqrt(lwa) * std::pow(k, 0.4);
  double armL = 0.44 * sy;
  double UA = 0.53 * armL, FA = 0.47 * armL;
  double hs = handf * std::pow(k, 0.7);
  double hand_c = 0.05 * hs;   // centro de la mano bajo la muñeca
  double neck_r = clampd(0.13 * Hh * (0.88 + 0.2 * sex), 0.03, 0.075) * (0.9 + 0.2 * muscle);

  if (ch) {   // miembros >= 2.5 px, hombros anchos, manos y pies grandes; la complexión sigue variando algo
    const double cw = std::pow(k, 0.75), g = clampd(0.5 * (wb - 1.0), -0.05, 0.09);
    sh_x = lerpd(0.245, 0.270, sex) * cw * (1.0 + g) * std::sqrt(shf);
    ch_hw = lerpd(0.168, 0.188, sex) * cw * (1.0 + g);
    ch_hz = 0.150 * cw * (1.0 + g);
    wa_hw = lerpd(0.140, 0.168, sex) * cw * (1.0 + 2.0 * g + 0.15 * belly);
    wa_hz = 0.135 * cw * (1.0 + g + 0.25 * belly);
    hi_hw = lerpd(0.190, 0.178, sex) * cw * (1.0 + g);
    hi_hz = 0.142 * cw * (1.0 + g);
    hx = 0.112 * cw;
    thigh_r = 0.090 * cw; knee_r = 0.084 * cw; calf_r = 0.084 * cw; ankle_r = 0.076 * cw;
    uar = lerpd(0.079, 0.086, sex) * cw; elb_r = 0.075 * cw; fa_r = 0.075 * cw; wr_r = 0.070 * cw;
    hs = 1.75 * cw;
    hand_c = 0.040 * hs;
    neck_r = 0.085 * cw;
    ah = 0.095 * cw;
    legL = hip_y - ah; L1 = 0.495 * legL; L2 = 0.505 * legL;
    armL = 0.46 * sy; UA = 0.53 * armL; FA = 0.47 * armL;
  }

  if (md) {   // base 48: hombros sólidos, miembros de 3-4 px, manos y pies legibles
    const double cw = std::pow(k, 0.75), g = clampd(0.55 * (wb - 1.0), -0.06, 0.12);
    sh_x = lerpd(0.212, 0.245, sex) * cw * (1.0 + 0.8 * g) * std::sqrt(shf);
    ch_hw = lerpd(0.152, 0.182, sex) * cw * (1.0 + g);
    ch_hz = 0.130 * cw * (1.0 + g);
    wa_hw = lerpd(0.122, 0.150, sex) * cw * (1.0 + 2.0 * g + 0.15 * belly);
    wa_hz = 0.112 * cw * (1.0 + g + 0.25 * belly);
    hi_hw = lerpd(0.180, 0.162, sex) * cw * (1.0 + g);
    hi_hz = 0.125 * cw * (1.0 + g);
    hx = 0.100 * cw;
    thigh_r = 0.088 * cw * (1.0 + 0.5 * g); knee_r = 0.073 * cw; calf_r = 0.076 * cw; ankle_r = 0.064 * cw;
    uar = lerpd(0.064, 0.073, sex) * cw * (1.0 + 0.5 * g); elb_r = 0.063 * cw; fa_r = 0.065 * cw; wr_r = 0.054 * cw;
    hs = 1.40 * cw;
    hand_c = 0.044 * hs;
    neck_r = 0.072 * cw;
    ah = 0.090 * cw;
    legL = hip_y - ah; L1 = 0.495 * legL; L2 = 0.505 * legL;
    armL = 0.47 * sy; UA = 0.53 * armL; FA = 0.47 * armL;
  }

  Builder B;
  B.mat("skin", P_str(p, "skin"));
  B.mats.set("eye", [] { Json e = Json::object(); e.set("ramp", "eye"); e.set("keep", true); return e; }());
  B.mat("shirt", O.c_top);
  B.mat("shirt2", O.c_top2);
  B.mat("pants", O.c_bottom);
  B.mat("shoes", O.c_shoes);
  B.mat("trim", O.c_trim);
  B.mat("jacket", O.c_top);
  B.mat("belt", O.c_belt);
  B.mat("metal", "metal");
  B.mat("gold", "gold");
  B.mat("wood", "wood");
  B.mat("hair", P_str(p, "hair"));
  if (rd_) {
    const bool skin_dark = P_str(p, "skin") == "skin_3";
    const double sk = skin_dark ? 0.58 : 0.77;   // luminosidad aproximada de la piel
    auto get = [&](const char* m) { return B.mats.get(m); };
    const std::string hc = P_str(p, "hair");
    if (hc != "hair_blond" && hc != "hair_white") {   // rubio y blanco conservan su color (es su rasgo)
      const Json hair0 = get("hair");
      if (hair0.is_array()) B.mats.set("hair", apart(hair0, sk, 0.24));
      else {   // rampas de pelo con nombre
        Json a = Json::array();
        for (const Rgb& c : ramp_colors(hair0)) a.push(hex_string(c));
        B.mats.set("hair", apart(a, sk, 0.24));
      }
    }
    double sk_v = sk;
    if (md) {   // a 48 se mide la piel real (la estimación dejaba alguna ropa del mismo valor)
      Json a = Json::array();
      for (const Rgb& c : ramp_colors(Json(P_str(p, "skin")))) a.push(hex_string(c));
      sk_v = value_of(a);
    }
    Json top = apart(get("shirt"), sk_v, 0.15);
    if (value_of(top) < 0.45) top = with_value(top, 0.47);   // nada de ropa casi negra sobre la hierba
    B.mats.set("shirt", top);
    B.mats.set("jacket", top);
    B.mats.set("shirt2", apart(get("shirt2"), value_of(top), 0.18));
    Json pants = apart(get("pants"), value_of(top), 0.16);
    if (value_of(pants) < 0.37) pants = with_value(pants, 0.38);
    B.mats.set("pants", pants);
    B.mats.set("shoes", with_value(get("shoes"), 0.30));
    if (md) {   // detalles (cinturón, botones, remates) siempre distintos de la prenda
      B.mats.set("belt", value_of(top) > 0.50 ? with_value(get("belt"), 0.30) : with_value(get("belt"), 0.68));
      B.mats.set("trim", apart(get("trim"), value_of(top), 0.18));
    }
  }

  // ---- esqueleto
  B.bone("root", "", 0, 0, 0);
  B.bone("pelvis", "root", 0, hip_y, 0);
  B.bone("spine", "pelvis", 0, waist_y - hip_y, 0, posture * 9.0, 0, 0);
  const double headbone_y = y_hb + 0.18 * Hh;
  B.bone("head", "spine", 0, headbone_y - waist_y, posture * 0.035, -posture * 7.0 - (md ? 11.0 : 0.0), 0, 0);
  struct SideD { const char* s; int sg; };
  const SideD sides[2] = {{"l", 1}, {"r", -1}};
  for (const SideD& sd : sides) {
    const std::string s = sd.s;
    const int sg = sd.sg;
    B.bone("thigh_" + s, "pelvis", sg * hx, 0, 0);
    B.bone("shin_" + s, "thigh_" + s, 0, -L1, 0);
    B.bone("foot_" + s, "shin_" + s, 0, -L2, 0);
    B.bone("arm_" + s, "spine", sg * sh_x, sy - waist_y, 0, 0, 0, sg * 7.0);
    B.bone("forearm_" + s, "arm_" + s, 0, -UA, 0);
  }
  const bool has_cape = O.cloak != "none";
  if (full) {   // huesos de objeto (el animador los coloca en el puño en cada fotograma)
    B.bone("item_r", "forearm_r", 0, -FA - hand_c, 0.01);
    B.bone("item_l", "forearm_l", 0, -FA - hand_c, 0.0);
  }
  std::string hs_ = O.hair_style;
  // casco o capucha: el pelo voluminoso no puede asomar por encima
  const bool hair_covered = full && (O.hat == "helmet" || O.hat == "miner" || O.hat == "hood");
  if (hair_covered && (hs_ == "curly" || hs_ == "messy" || hs_ == "mohawk" || hs_ == "bun" || hs_ == "pigtails")) hs_ = "short";
  const bool hair_tail = (hs_ == "ponytail" || hs_ == "pigtails" || hs_ == "braids");
  const double Cy = 0.32 * Hh;
  const double rx = (ch ? 0.455 : (md ? 0.445 : (0.355 + 0.06 * st) * facew)) * Hh, ry = 0.5 * Hh, rz = (rd_ ? 0.43 : 0.40 + 0.05 * st) * Hh;
  double cape_len = 0;
  if (full && !has_cape) B.bone("cape", "spine", 0, sy - waist_y + 0.015, -(ch_hz * 0.85), 6.0, 0, 0);
  if (has_cape) {
    cape_len = O.cloak == "short" ? (sy - hip_y) * 1.05 : (sy - (hip_y - L1 * 0.85));
    B.bone("cape", "spine", 0, sy - waist_y + 0.015, -(ch_hz * 0.85), 6.0, 0, 0);
  }
  if (full) {   // capa en 4 tramos articulados (la simulación de persona_moves los mueve)
    const double seg = (has_cape ? cape_len : sy - hip_y) * 0.25;
    B.bone("cape2", "cape", 0, -seg, -0.008);
    B.bone("cape3", "cape2", 0, -seg, -0.006);
    B.bone("cape4", "cape3", 0, -seg, -0.004);
  }
  if (hair_tail) B.bone("hairtail", "head", 0, Cy + 0.1 * ry, -rz * 0.8, 8.0, 0, 0);

  // ---- piernas
  const bool is_dress = O.top == "dress", is_robe = O.top == "robe";
  const bool trousers = O.bottom == "trousers" && !is_robe && !is_dress;
  const bool shorts = O.bottom == "shorts" && !is_robe && !is_dress;
  Limb th{"", {0, 0.01, 0}, {0, -L1, 0}, {{0, thigh_r}, {1, knee_r}}};
  Limb sh{"", {0, 0, 0}, {0, -L2, 0}, {{0, knee_r}, {0.28, calf_r}, {1, ankle_r}}};
  const double foot_w = (ch ? 0.088 : md ? 0.074 : 0.044 * footf * (0.9 + 0.1 * wb)) * std::pow(k, 0.8);
  const double foot_len = (ch ? 1.3 : md ? 1.15 : footf) * std::pow(k, 0.8);
  for (const SideD& sd : sides) {
    const std::string s = sd.s;
    th.bone = "thigh_" + s; sh.bone = "shin_" + s;
    const std::string fb = "foot_" + s;
    if (trousers) {
      th.emit(B, "thigh", 0, 1, 0.0, "pants");
      sh.emit(B, "shin", 0, 1, 0.0, "pants");
    } else if (shorts) {
      th.emit(B, "thigh", 0, 0.62, 0.0, "pants");
      th.emit(B, "thigh", 0.55, 1, -0.0015, "skin");
      sh.emit(B, "shin", 0, 1, 0.0, "skin");
    } else {
      th.emit(B, "thigh", 0, 1, 0.0, "skin");
      sh.emit(B, "shin", 0, 1, 0.0, "skin");
    }
    // pie
    const std::string footmat = (O.foot == "bare") ? "skin" : (O.foot == "sandals" ? "skin" : "shoes");
    B.taper("foot", fb, 0, -ah + foot_w * 0.95, -0.04 * foot_len, 0, -ah + foot_w * 0.80, 0.13 * foot_len, foot_w * 0.95, foot_w * 0.80, footmat);
    B.ell("ankle", fb, 0, -ah * 0.35, -0.005, ankle_r * 1.15, ah * 0.75, ankle_r * 1.2, footmat == "skin" && O.foot != "bare" ? "skin" : footmat);
    if (O.foot == "sandals") {
      B.ell("sole", fb, 0, -ah + 0.010, 0.045 * foot_len, foot_w * 1.05, 0.011, 0.125 * foot_len, "shoes");
      B.ell("strap", fb, 0, -ah + 0.055, 0.05 * foot_len, foot_w * 0.95, 0.011, 0.022, "shoes");
    }
    if (O.foot == "boots") {
      sh.emit(B, "boot", 0.60, 1.0, 0.011, "shoes");
      B.taper("boot_cuff", "shin_" + s, 0, -L2 * 0.62, 0, 0, -L2 * 0.62 - 0.012, 0, calf_r + 0.016, calf_r + 0.014, "shoes");
    }
  }
  // ---- torso (esqueleto de volúmenes; el material depende de la ropa)
  const bool bare = O.top == "none";
  const bool layered = (O.top == "jacket" || O.top == "coat" || O.top == "vest");
  const std::string tmat = bare ? "skin" : (layered ? "shirt2" : "shirt");
  const std::string lowmat = (is_robe || is_dress) ? "shirt" : ((O.bottom == "trousers" || O.bottom == "shorts" || O.bottom == "skirt" || O.bottom == "long_skirt") ? "pants" : "pants");
  const std::string lowtop = (O.top == "tunic" || is_robe || is_dress || O.top == "coat") ? "shirt" : lowmat;
  const double zr_ch = ch_hz / ch_hw, zr_wa = wa_hz / wa_hw, zr_hi = hi_hz / hi_hw;
  const double y_s = waist_y;   // origen del hueso spine
  auto Ys = [&](double y) { return y - y_s; };
  auto Yp = [&](double y) { return y - hip_y; };
  B.ell("pelvis", "pelvis", 0, 0.035, 0, hi_hw, 0.095 * std::sqrt(k), hi_hz, lowtop);
  B.frus("waist_lo", "spine", 0, Ys(hip_y + 0.03), 0, 0, 0, 0, hi_hw * 0.94, wa_hw, 0.5 * (zr_hi + zr_wa), lowtop);
  B.frus("waist_hi", "spine", 0, 0, 0, 0, Ys(cy_), 0, wa_hw, ch_hw * 0.93, 0.5 * (zr_wa + zr_ch), tmat);
  if (belly > 0.03)
    B.ell("belly", "spine", 0, Ys(waist_y - 0.015), wa_hz * 0.55 + 0.02 * belly, wa_hw * (0.78 + 0.10 * belly), 0.075 + 0.045 * belly, wa_hz * (0.62 + 0.55 * belly), lowtop == "pants" ? "shirt" : lowtop);
  B.ell("chest", "spine", 0, Ys(cy_), 0, ch_hw, 0.40 * T, ch_hz, tmat);
  if (sex < 0.4 && age > 13) {   // busto
    const double bs = (0.4 - sex) / 0.4;
    for (int sg : {1, -1}) B.ell("bust", "spine", sg * ch_hw * 0.42, Ys(cy_ + 0.06 * T), ch_hz * 0.80, ch_hw * 0.36, 0.17 * T, ch_hz * (0.42 + 0.22 * bs), tmat);
  }
  B.ell("yoke", "spine", 0, Ys(sy - 0.012), -0.005, sh_x + 0.006, 0.058 * kw + 0.01 * muscle, ch_hz * 0.95, bare || O.top == "tank" ? "skin" : (layered ? "shirt2" : "shirt"));
  if (O.top == "tank") {   // tirantes: el yugo es piel, la camiseta cubre el pecho
    B.ell("tank_yoke", "spine", 0, Ys(sy - 0.06), 0.0, ch_hw * 0.92, 0.055 * kw, ch_hz * 0.97, "shirt");
  }
  // cuello
  const double neck_top = headbone_y + 0.05 * Hh;
  B.taper("neck", "spine", 0, Ys(sy - 0.05), 0, 0, Ys(neck_top), posture * 0.02, neck_r * 1.12, neck_r * 0.96, "skin");

  // ---- brazos
  Limb ua{"", {0, 0.01, 0}, {0, -UA, 0}, {{0, uar}, {1, elb_r}}};
  Limb fa{"", {0, 0, 0}, {0, -FA, 0}, {{0, elb_r * 0.98}, {0.25, fa_r}, {1, wr_r}}};
  std::string sleeve_mat = "shirt";
  double sleeve_up = 0.0, sleeve_fa = 0.0, sleeve_infl = 0.009;
  if (O.top == "shirt_short") { sleeve_up = 0.62; }
  else if (O.top == "shirt_long") { sleeve_up = 1.0; sleeve_fa = 1.0; }
  else if (O.top == "tunic") { if (O.short_sleeves) sleeve_up = 0.7; else { sleeve_up = 1.0; sleeve_fa = 1.0; } }
  else if (O.top == "vest") { sleeve_mat = "shirt2"; if (O.short_sleeves) sleeve_up = 0.65; else { sleeve_up = 1.0; sleeve_fa = 1.0; } }
  else if (O.top == "jacket" || O.top == "coat") { sleeve_mat = "jacket"; sleeve_up = 1.0; sleeve_fa = 1.0; sleeve_infl = 0.014; }
  else if (is_robe) { sleeve_up = 1.0; sleeve_fa = 1.0; sleeve_infl = 0.02; }
  else if (is_dress) { sleeve_up = O.short_sleeves ? 0.45 : 0.0; }
  const bool glovesOn = O.gloves;
  B.mat("gloves", "c_leather");
  for (const SideD& sd : sides) {
    const std::string s = sd.s;
    ua.bone = "arm_" + s; fa.bone = "forearm_" + s;
    ua.emit(B, "upper_arm", 0, 1, 0.0, "skin");
    fa.emit(B, "forearm", 0, 1, 0.0, "skin");
    B.ell("deltoid", "arm_" + s, 0, 0.0, 0, uar * 1.08, uar * 1.08, uar * 1.06, bare || O.top == "tank" ? "skin" : (sleeve_up > 0 ? sleeve_mat : "skin"));
    if (sleeve_up > 0) ua.emit(B, "sleeve", 0, sleeve_up, sleeve_infl, sleeve_mat);
    if (sleeve_fa > 0) {
      if (is_robe) {   // manga ancha
        B.taper("sleeve", "forearm_" + s, 0, 0, 0, 0, -FA * 0.95, 0, elb_r + 0.02, fa_r + 0.05, sleeve_mat);
        B.taper("cuff", "forearm_" + s, 0, -FA * 0.9, 0, 0, -FA * 1.0, 0, fa_r + 0.05, fa_r + 0.05, "trim");
      } else {
        fa.emit(B, "sleeve", 0, 1.0, sleeve_infl, sleeve_mat);
        if (O.top == "shirt_long" || O.top == "jacket" || O.top == "coat" || O.top == "tunic") fa.emit(B, "cuff", md ? 0.78 : 0.86, 0.98, sleeve_infl + 0.004, (O.top == "jacket" || O.top == "coat") ? "trim" : "shirt2");
      }
    }
    if (sleeve_up > 0 && sleeve_up < 1.0 && O.top != "dress") ua.emit(B, "hem", sleeve_up - 0.1, sleeve_up, sleeve_infl + 0.004, O.top == "vest" ? "shirt2" : "shirt");
    if (glovesOn) { fa.emit(B, "glove", 0.70, 1.0, 0.007, "gloves"); }
    B.ell("hand", "forearm_" + s, 0, -FA - hand_c, 0.004, 0.030 * hs, 0.058 * hs, 0.040 * hs, glovesOn ? "gloves" : "skin");
    B.ell("thumb", "forearm_" + s, sd.sg * -0.0, -FA - hand_c * 0.55, 0.036 * hs, 0.014 * hs, 0.026 * hs, 0.014 * hs, glovesOn ? "gloves" : "skin");
  }

  // ---- prendas de torso por capas
  const double infl = 0.014;
  if (layered) {
    const std::string jm = "jacket";
    B.ell("jk_chest", "spine", 0, Ys(cy_), 0, ch_hw + infl, 0.40 * T + infl, ch_hz + infl, jm);
    B.frus("jk_waist", "spine", 0, 0, 0, 0, Ys(cy_), 0, wa_hw + infl, ch_hw * 0.93 + infl, 0.5 * (zr_wa + zr_ch), jm);
    B.frus("jk_waist_lo", "spine", 0, Ys(hip_y + 0.03), 0, 0, 0, 0, hi_hw * 0.94 + infl, wa_hw + infl, 0.5 * (zr_hi + zr_wa), jm);
    if (O.top != "vest") B.ell("jk_yoke", "spine", 0, Ys(sy - 0.012), -0.005, sh_x + 0.006 + infl * 0.8, 0.058 * kw + 0.01 * muscle + infl * 0.8, ch_hz * 0.95 + infl, jm);
    else B.ell("jk_yoke", "spine", 0, Ys(sy - 0.02), -0.005, ch_hw * 0.80, 0.05 * kw, ch_hz * 0.95 + infl, jm);
    if (belly > 0.03) B.ell("jk_belly", "spine", 0, Ys(waist_y - 0.015), wa_hz * 0.55 + 0.02 * belly, wa_hw * (0.78 + 0.10 * belly) + infl, 0.075 + 0.045 * belly, wa_hz * (0.62 + 0.55 * belly) + infl, jm);
    if (O.top != "vest") {
      for (const SideD& sd : sides) B.ell("jk_deltoid", "arm_" + std::string(sd.s), 0, 0.0, 0, uar * 1.08 + infl, uar * 1.08 + infl, uar * 1.06 + infl, jm);
    }
    if (O.open_front) B.ell("open", "spine", 0, Ys(cy_ - 0.05 * T), ch_hz + infl * 0.4, 0.016, 0.38 * T, 0.012, "shirt2");
    if (O.top == "coat") {
      const double hem = hip_y - L1 * 0.92;
      B.frus("coat_skirt", "pelvis", 0, Yp(waist_y), 0, 0, Yp(hem), 0, wa_hw + infl, hi_hw + 0.085 + infl, 0.78, jm);
      B.frus("coat_hem", "pelvis", 0, Yp(hem) + 0.04, 0, 0, Yp(hem), 0, hi_hw + 0.085 + infl + 0.004, hi_hw + 0.088 + infl, 0.78, "trim");
    }
    // cuello / solapa
    B.ell("collar", "spine", 0, Ys(sy + 0.012), 0.0, neck_r * 1.55, 0.032, neck_r * 1.55, O.top == "vest" ? "shirt2" : jm);
  } else if (O.top == "tunic") {
    const double hem = hip_y - L1 * 0.42;
    B.frus("tunic_skirt", "pelvis", 0, Yp(waist_y - 0.01), 0, 0, Yp(hem), 0, wa_hw + 0.012, hi_hw + 0.055, 0.82, "shirt");
    B.frus("tunic_hem", "pelvis", 0, Yp(hem) + 0.035, 0, 0, Yp(hem), 0, hi_hw + 0.052, hi_hw + 0.056, 0.82, "trim");
    B.ell("collar", "spine", 0, Ys(sy + 0.008), 0.0, neck_r * 1.5, 0.026, neck_r * 1.5, "trim");
  } else if (is_robe) {
    const double hem = ah + 0.07;
    const double flare = 0.125 + 0.03 * wb;
    B.frus("robe_skirt", "pelvis", 0, Yp(waist_y - 0.01), 0, 0, Yp(hem), 0, wa_hw + 0.012, hi_hw + flare, 0.86, "shirt");
    B.frus("robe_hem", "pelvis", 0, Yp(hem) + 0.05, 0, 0, Yp(hem), 0, hi_hw + flare - 0.004, hi_hw + flare, 0.86, "trim");
    B.ell("collar", "spine", 0, Ys(sy + 0.012), 0.0, neck_r * 1.65, 0.034, neck_r * 1.65, "trim");
    B.ell("robe_front", "spine", 0, Ys(cy_ - 0.05 * T), ch_hz + 0.004, 0.018, 0.40 * T, 0.012, "trim");
    // sobrehombro / esclavina
    B.ell("mantle", "spine", 0, Ys(sy - 0.006), 0.0, sh_x + 0.03, 0.045 * kw, ch_hz + 0.016, "shirt");
  } else if (is_dress) {
    const double hem = hip_y - L1 - L2 * 0.12;
    B.frus("dress_skirt", "pelvis", 0, Yp(waist_y - 0.01), 0, 0, Yp(hem), 0, wa_hw + 0.01, hi_hw + 0.10, 0.84, "shirt");
    B.frus("dress_hem", "pelvis", 0, Yp(hem) + 0.03, 0, 0, Yp(hem), 0, hi_hw + 0.097, hi_hw + 0.101, 0.84, "trim");
    B.ell("neckline", "spine", 0, Ys(sy - 0.03), 0.0, ch_hw * 0.6, 0.03, ch_hz * 0.9, "shirt");
  } else if (O.top == "shirt_short" || O.top == "shirt_long") {
    B.ell("collar", "spine", 0, Ys(sy + 0.006), 0.0, neck_r * 1.45, 0.022, neck_r * 1.45, "shirt2");
  }
  // faldas / pantalón sobre cuerpo (si no hay prenda larga)
  if (!is_robe && !is_dress && (O.bottom == "skirt" || O.bottom == "long_skirt")) {
    const double hem = O.bottom == "skirt" ? hip_y - L1 * 0.55 : hip_y - L1 - L2 * 0.38;
    const double fl = O.bottom == "skirt" ? 0.07 : 0.10;
    B.frus("skirt", "pelvis", 0, Yp(waist_y - 0.012), 0, 0, Yp(hem), 0, wa_hw + 0.014, hi_hw + fl, 0.84, "pants");
    B.frus("skirt_hem", "pelvis", 0, Yp(hem) + 0.025, 0, 0, Yp(hem), 0, hi_hw + fl - 0.004, hi_hw + fl, 0.84, "trim");
  }
  if (O.top == "vest" || O.top == "jacket") {
    if (O.bottom == "skirt" || O.bottom == "long_skirt") { /* falda ya añadida */ }
  }
  // a 48 el guardia lleva tabardo con su color: se reconoce a primera vista
  const bool tabard = md && role == "guardia" && !O.apron;
  if (tabard) {
    B.mat("tabard", O.c_trim);
    B.mats.set("tabard", apart(B.mats.get("tabard"), value_of(B.mats.get("shirt")), 0.22));
    const double z = ch_hz + (layered ? 0.014 : 0.0) + 0.004, top_y = sy - 0.06, bot_y = hip_y - 0.10;
    B.box("tabard", "spine", 0, Ys((top_y + bot_y) * 0.5), z, ch_hw * 0.52, (top_y - bot_y) * 0.5, 0.012, 0.008, "tabard");
    B.box("tabard_back", "spine", 0, Ys((top_y + bot_y) * 0.5), -z, ch_hw * 0.52, (top_y - bot_y) * 0.5, 0.012, 0.008, "tabard");
  }
  // cinturón
  if (O.belt || is_robe) {
    const double bw_ = wa_hw * 1.05 + 0.014;
    B.frus("belt", "spine", 0, md ? -0.035 : -0.02, 0, 0, md ? 0.03 : 0.02, 0, bw_, bw_, wa_hz / wa_hw * 1.02, "belt");
    B.box("buckle", "spine", 0, 0.0, wa_hz * 1.07 + 0.014, 0.022, 0.018, 0.008, 0.004, "gold");
  }
  // delantal
  if (O.apron) {
    B.mat("apron", O.c_apron);
    const double top_y = cy_ - 0.04 * T, bot_y = hip_y - L1 * 0.55;
    B.box("apron", "spine", 0, Ys((top_y + bot_y) * 0.5), ch_hz * 0.85 + 0.035 + 0.04 * belly, wa_hw * 0.98, (top_y - bot_y) * 0.5, 0.011, 0.008, "apron");
    B.box("apron_bib", "spine", 0, Ys(cy_ + 0.06 * T), ch_hz * 0.95 + 0.008, ch_hw * 0.55, 0.19 * T, 0.011, 0.006, "apron");
    B.taper("apron_strap", "spine", -ch_hw * 0.5, Ys(cy_ + 0.18 * T), 0.0, -ch_hw * 0.6, Ys(sy + 0.01), -0.01, 0.01, 0.01, "apron");
    B.taper("apron_strap", "spine", ch_hw * 0.5, Ys(cy_ + 0.18 * T), 0.0, ch_hw * 0.6, Ys(sy + 0.01), -0.01, 0.01, 0.01, "apron");
  }
  // bufanda
  if (O.scarf) {
    B.ell("scarf", "spine", 0, Ys(sy + 0.012), 0.004, neck_r * 1.75, 0.04, neck_r * 1.75, "trim");
    B.taper("scarf_tail", "spine", sex > 0.5 ? 0.05 : -0.05, Ys(sy - 0.01), ch_hz * 0.95, sex > 0.5 ? 0.06 : -0.06, Ys(sy - 0.16), ch_hz * 0.95, 0.025, 0.02, "trim");
  }
  // capa
  if (has_cape) {
    B.mat("cloak", O.c_cloak);
    const double cw = sh_x + 0.05;
    if (full) {   // capa con vuelo: 4 tramos que se ensanchan, con pliegues y surcos en sombra
      {
        const Json base = ramp_json(O.c_cloak);
        B.mats.set("cloak_fold", base.is_array() ? with_value(base, value_of(base) * 0.66) : base);
      }
      const double seg = cape_len * 0.25;
      const char* bn[4] = {"cape", "cape2", "cape3", "cape4"};
      for (int k = 0; k < 4; k++) {
        const double w0 = cw * (0.80 + 0.105 * k), w1 = cw * (0.80 + 0.105 * (k + 1));
        B.frus(bn[k], bn[k], 0, 0.012, -0.012, 0, -seg * 1.05, -0.014, w0, w1, 0.12, "cloak");
        for (int i = -1; i <= 1; i++)   // lomos del pliegue
          B.taper("cape_rib", bn[k], i * w0 * 0.62, 0.0, -0.022, i * w1 * 0.66, -seg, -0.024, 0.014 + 0.003 * k, 0.017 + 0.003 * k, "cloak");
        for (int sg : {1, -1})          // surcos
          B.taper("cape_groove", bn[k], sg * w0 * 0.32, 0.0, -0.034, sg * w1 * 0.34, -seg, -0.036, 0.015 + 0.003 * k, 0.018 + 0.003 * k, "cloak_fold");
      }
      for (int i = -2; i <= 2; i++)   // bajo ondulado
        B.ell("cape_hem", "cape4", i * cw * 0.5, -seg - (i % 2 == 0 ? 0.018 : -0.004), -0.018, cw * 0.27, 0.035, 0.028, i % 2 == 0 ? "cloak" : "cloak_fold");
      // la capa cae sobre los hombros y cierra con un cuello
      for (int sg : {1, -1}) {
        B.ell("cape_drape", "spine", sg * sh_x * 0.78, Ys(sy - 0.004), -0.028, 0.070, 0.036, ch_hz * 0.80, "cloak");
        B.taper("cape_collar", "spine", sg * sh_x * 0.70, Ys(sy + 0.012), -0.015, 0, Ys(sy + 0.042), -ch_hz * 0.80, 0.022, 0.030, "cloak_fold");
      }
    } else {
      B.box("cape", "cape", 0, -cape_len * 0.5, -0.012, cw, cape_len * 0.5, 0.013, 0.010, "cloak");
    }
    B.ell("cape_top", "cape", 0, 0.0, 0.0, cw, 0.03, 0.030, "cloak");
    B.ell("clasp", "spine", 0, Ys(sy - 0.01), ch_hz + 0.012, 0.016, 0.016, 0.012, "gold");
    B.taper("cape_tie", "spine", -ch_hw * 0.7, Ys(sy), 0.02, ch_hw * 0.7, Ys(sy), 0.02, 0.012, 0.012, "cloak");
  }
  // bolsas
  if (O.bag == "backpack") {
    B.mat("bag", O.c_bag);
    B.box("pack", "spine", 0, Ys(cy_ - 0.02), -(ch_hz + 0.065), ch_hw * 0.72, 0.15 * kw + 0.05, 0.065, 0.035, "bag");
    B.box("pack_flap", "spine", 0, Ys(cy_ + 0.11), -(ch_hz + 0.07), ch_hw * 0.70, 0.04, 0.066, 0.02, "belt");
    B.ell("bedroll", "spine", 0, Ys(sy + 0.01), -(ch_hz + 0.075), ch_hw * 0.8, 0.036, 0.04, "trim");
    for (int sg : {1, -1}) B.taper("strap", "spine", sg * ch_hw * 0.55, Ys(sy - 0.01), 0.02, sg * ch_hw * 0.5, Ys(waist_y + 0.06), ch_hz * 0.9, 0.011, 0.011, "belt");
  } else if (O.bag == "satchel") {
    B.mat("bag", O.c_bag);
    B.box("satchel", "pelvis", -(hi_hw + 0.055), -0.02, 0.0, 0.034, 0.075, 0.085, 0.022, "bag");
    B.taper("satchel_strap", "spine", 0.10, Ys(sy - 0.01), 0.06, -ch_hw * 0.95, Ys(waist_y - 0.08), ch_hz * 0.7, 0.011, 0.011, "belt");
    B.taper("satchel_strap", "spine", -ch_hw * 0.95, Ys(waist_y - 0.08), ch_hz * 0.7, -(hi_hw + 0.05), Ys(waist_y - 0.06), 0.03, 0.011, 0.011, "belt");
  } else if (O.bag == "pouch") {
    B.mat("bag", O.c_bag);
    B.box("pouch", "spine", -(wa_hw * 0.62), Ys(waist_y - 0.045), wa_hz * 1.0 + 0.032, 0.036, 0.04, 0.03, 0.016, "bag");
    if (!O.belt) B.frus("belt", "spine", 0, -0.02, 0, 0, 0.02, 0, wa_hw * 1.05 + 0.014, wa_hw * 1.05 + 0.014, wa_hz / wa_hw * 1.02, "belt");
  }
  // objetos en la mano
  {
    const double hr = ch ? 0.036 : (md ? 0.027 : 0.017), tk = ch ? 1.9 : (md ? 1.45 : 1.0);   // grosor de mangos y cabezas de herramienta
    const double ox = rd_ ? -(fa_r + (md ? 0.095 : 0.050)) : 0.0, oz = rd_ ? 0.050 : 0.0;   // fuera del brazo para que no lo tape
    const std::string hb = "forearm_r";
    const double gy = -FA - hand_c;   // centro de la mano
    if (O.held == "staff" || O.held == "spear" || O.held == "hoe") {
      const double top = std::fmin(Ht + 0.02 - 0.0, 1.0 * Ht + 0.05);
      const double len_up = std::fmin(top - (hip_y - 0.2), 0.95) ;
      (void)len_up;
      const double ytop = (Ht * (md ? 1.10 : 0.97)) - (sy - UA - FA - hand_c) * 0.0;   // altura absoluta deseada de la punta
      // el brazo cuelga con la mano a y_h (absoluto); medimos el bastón en vertical respecto a la mano
      const double y_hand = sy - UA - FA - hand_c;
      const double up = ytop - y_hand, down = y_hand - 0.0;
      B.taper("staff", hb, ox, gy - down * (md ? 0.90 : 0.98), oz, ox, gy + up, oz, hr, hr, "wood");
      if (O.held == "staff") {
        B.ell("orb", hb, ox, gy + up + 0.025, oz, tk * 0.034, tk * 0.038, tk * 0.034, "gold");
        B.taper("claw", hb, ox, gy + up - 0.05, oz, ox, gy + up, oz, 0.022, 0.012, "wood");
      } else if (O.held == "spear") {
        B.taper("spear_tip", hb, ox, gy + up - 0.01, oz, ox, gy + up + 0.17, oz, tk * 0.026, 0.002, "metal");
        B.taper("spear_band", hb, ox, gy + up - 0.04, oz, ox, gy + up - 0.01, oz, 0.02, 0.02, "trim");
      } else {
        B.taper("hoe_blade", hb, ox, gy + up - 0.01, oz, ox, gy + up - 0.01, oz + 0.14, 0.02, 0.02, "metal");
        B.box("hoe_blade2", hb, ox, gy + up - 0.035, oz + 0.145, tk * 0.016, tk * 0.040, tk * 0.016, 0.006, "metal");
      }
    } else if (O.held == "hammer") {
      B.taper("handle", hb, ox, gy - 0.12, oz, ox, gy + 0.20, oz, hr, hr, "wood");
      B.box("hammer_head", hb, ox, gy + 0.22, oz, (rd_ ? 1.45 : 1.0) * 0.04, (rd_ ? 1.3 : 1.0) * 0.05, (rd_ ? 1.3 : 1.0) * 0.085, 0.01, "metal");
    } else if (O.held == "pickaxe") {
      B.taper("handle", hb, ox, gy - 0.18, oz, ox, gy + 0.30, oz, hr, hr, "wood");
      B.taper("pick_l", hb, ox, gy + 0.31, oz, ox, gy + 0.27, oz + 0.20, tk * 0.022, 0.012, "metal");
      B.taper("pick_r", hb, ox, gy + 0.31, oz, ox, gy + 0.27, oz + -0.20, tk * 0.022, 0.012, "metal");
    } else if (O.held == "torch") {
      B.taper("handle", hb, ox, gy - 0.12, oz, ox, gy + 0.24, oz, hr, hr, "wood");
      B.ell("flame", hb, ox, gy + 0.31, oz, tk * 0.040, tk * 0.06, tk * 0.040, "gold");
    } else if (O.held == "sword") {
      B.taper("scabbard", "pelvis", hi_hw + 0.055, 0.0, -0.01, hi_hw + 0.06, -0.37, -0.20, 0.021, 0.017, "wood");
      B.box("hilt", "pelvis", hi_hw + 0.052, 0.045, 0.02, 0.014, 0.012, 0.045, 0.005, "gold", -25, 0, 0);
      B.taper("scab_tip", "pelvis", hi_hw + 0.060, -0.36, -0.195, hi_hw + 0.06, -0.39, -0.22, 0.019, 0.012, "metal");
    }
  }

  if (full) {
    if (!eq->main_hand.empty()) add_main_item(B, eq->main_hand, eq->material, O.gloves ? "gloves" : "skin");
    if (!eq->off_hand.empty()) add_off_item(B, eq->off_hand, eq->material, (O.c_top == "c_grey" || O.c_top == "c_charcoal" || O.c_top == "c_white") ? std::string("c_crimson") : O.c_top,
                                               O.gloves ? "gloves" : "skin", FA, hand_c);
    if (!eq->body.empty()) {   // armaduras sobre la ropa
      const double a = (layered ? infl : 0.0) + 0.016;
      const std::string& k2 = eq->body;
      if (k2 == "leather") B.mat("armor", "c_leather");
      else {
        B.mat("armor", "metal");
        B.mats.set("armor", persona_material_ramp(k2 == "chain" ? "iron" : (eq->material == "wood" ? "iron" : eq->material)));
      }
      B.mats.set("armor_trim", persona_material_ramp(k2 == "leather" ? "wood" : (k2 == "plate" ? "gold" : "steel")));
      B.ell("am_chest", "spine", 0, Ys(cy_), 0, ch_hw + a, 0.40 * T + a * 0.6, ch_hz + a, "armor");
      B.frus("am_waist", "spine", 0, Ys(hip_y + 0.03), 0, 0, Ys(cy_), 0, wa_hw + a, ch_hw * 0.95 + a, 0.5 * (zr_wa + zr_ch), "armor");
      B.ell("am_yoke", "spine", 0, Ys(sy - 0.02), -0.005, ch_hw * 0.90 + a, 0.05 * kw, ch_hz * 0.95 + a, "armor");
      B.frus("am_belt", "spine", 0, -0.035, 0, 0, 0.025, 0, wa_hw + a + 0.012, wa_hw + a + 0.012, wa_hz / wa_hw * 1.03, "armor_trim");
      for (const SideD& sd : sides) {
        const std::string arm = std::string("arm_") + sd.s;
        const double pr = k2 == "plate" ? 1.55 : (k2 == "chain" ? 1.25 : 1.2);
        B.ell("am_pauldron", arm, sd.sg * 0.012, 0.0, 0, uar * pr, uar * pr * 0.85, uar * pr, k2 == "leather" ? "armor_trim" : "armor");
        if (k2 == "chain") { Limb u2 = ua; u2.bone = arm; u2.emit(B, "am_sleeve", 0, 0.7, 0.02, "armor"); }
        if (k2 == "plate") {
          Limb f2 = fa; f2.bone = std::string("forearm_") + sd.s;
          f2.emit(B, "am_bracer", 0.45, 0.85, 0.022, "armor");
          Limb s2 = sh; s2.bone = std::string("shin_") + sd.s;
          s2.emit(B, "am_greave", 0.0, 0.55, 0.018, "armor");
        }
      }
      if (k2 == "plate") {
        B.box("am_ridge", "spine", 0, Ys(cy_ + 0.02), ch_hz + a + 0.004, 0.016, 0.30 * T, 0.012, 0.006, "armor_trim");
        B.ell("am_gorget", "spine", 0, Ys(sy + 0.012), 0.0, neck_r * 1.6, 0.032, neck_r * 1.6, "armor_trim");
        B.frus("am_fauld", "pelvis", 0, Yp(waist_y - 0.03), 0, 0, Yp(hip_y - L1 * 0.22), 0, wa_hw + a, hi_hw + 0.035, 0.84, "armor");
      } else if (k2 == "chain") {
        B.frus("am_skirt", "pelvis", 0, Yp(waist_y - 0.03), 0, 0, Yp(hip_y - L1 * 0.34), 0, wa_hw + a, hi_hw + 0.04, 0.84, "armor");
      } else {
        B.taper("am_strap", "spine", -ch_hw * 0.75, Ys(sy - 0.04), ch_hz + a, ch_hw * 0.60, Ys(waist_y + 0.02), wa_hz + a, 0.022, 0.022, "armor_trim");
      }
      if (md && k2 == "chain")
        for (int gy_ = 0; gy_ < 6; gy_++)
          for (int gx_ = -2; gx_ <= 2; gx_++)
            for (int fz : {1, -1})
              B.det("spine", gx_ * 0.055 + (gy_ % 2) * 0.027, Ys(cy_ + 0.14 - gy_ * 0.055), fz * (ch_hz + a + 0.006), 0, 0, (double)fz, {"armor"}, {{0, 0, -1}});
      if (md && k2 != "chain")
        for (int sg : {1, -1}) B.det("spine", sg * ch_hw * 0.48, Ys(cy_ + 0.09), ch_hz + a + 0.006, sg * 0.3, 0, 1, {"armor"}, {{0, 0, 2}, {0, 1, 1}});
    }
  }

  // ---- cabeza
  B.ell("head", "head", 0, Cy, 0.0, rx, ry, rz, "skin");
  // pómulos/mandíbula: ensancha ligeramente la parte baja de la cara según constitución
  B.ell("jaw", "head", 0, Cy - 0.46 * ry, 0.10 * rz, rx * (0.84 + 0.10 * sex), 0.50 * ry, rz * 0.86, "skin");
  if (!rd_) {
    B.ell("ear", "head", rx * 0.96, Cy - 0.06 * ry, -0.06 * rz, 0.035 * Hh, 0.085 * Hh, 0.065 * Hh, "skin");
    B.ell("ear", "head", -rx * 0.96, Cy - 0.06 * ry, -0.06 * rz, 0.035 * Hh, 0.085 * Hh, 0.065 * Hh, "skin");
  }
  if (!rd_ && nosef > 0.05) B.ell("nose", "head", 0, Cy - 0.22 * ry, rz * 0.95, 0.032 * Hh * (0.6 + 0.6 * nosef), 0.062 * Hh, 0.04 * Hh * (0.4 + 0.9 * nosef), "skin");
  // ojos: misma representación que humanoid (elipsoides oscuros de rampa 'eye', keep=true)
  if (ch) {
    // mismos ojos, a medida de píxel: 1 px de ancho x 2 de alto, centrados en píxel y con 2 px de separación (16 px/m)
    const double ex = 1.5 / 16.0, ey = Cy - 0.20 * ry;
    const double sf = std::sqrt(std::fmax(0.05, 1.0 - (ex / rx) * (ex / rx) - 0.04));
    for (int sg : {1, -1}) B.ell(sg > 0 ? "eye_l" : "eye_r", "head", sg * ex, ey, rz * sf + 0.006, 0.040, 0.078, 0.048, "eye");
  } else if (!md) {   // a 48 los ojos son detalles de píxel (ver add_details)
    const double ersc = eyesz * std::fmax(Hh, 0.38);
    const double erx = 0.088 * ersc, ery = 0.13 * ersc, erz = 0.09 * ersc;
    const double ex = 0.50 * rx * eyesp, ey = Cy - 0.08 * ry;
    const double sf = std::sqrt(std::fmax(0.05, 1.0 - (ex / rx) * (ex / rx) - ((ey - Cy) / ry) * ((ey - Cy) / ry)));
    const double ez = rz * sf + 0.05 * erz;
    B.ell("eye_l", "head", ex, ey, ez, erx, ery, erz, "eye");
    B.ell("eye_r", "head", -ex, ey, ez, erx, ery, erz, "eye");
    if (brows > 0.05) {
      const double bt = 0.012 + 0.016 * brows;
      for (int sg : {1, -1}) B.ellr("brow", "head", sg * ex, ey + ery * 3.0, ez - 0.01 * Hh, erx * 1.3, bt * Hh * 0.8, erz * 0.7, 0, 0, sg * 8.0, "hair");
    }
    if (O.glasses) {
      for (int sg : {1, -1}) {
        B.taper("glass_top", "head", sg * (ex - erx * 1.9), ey + ery * 1.9, ez + 0.004, sg * (ex + erx * 1.9), ey + ery * 1.9, ez + 0.004, 0.006, 0.006, "metal");
        B.taper("glass_bot", "head", sg * (ex - erx * 1.9), ey - ery * 1.9, ez + 0.004, sg * (ex + erx * 1.9), ey - ery * 1.9, ez + 0.004, 0.006, 0.006, "metal");
        B.taper("glass_side", "head", sg * (ex + erx * 1.9), ey + ery * 1.9, ez + 0.004, sg * (ex + erx * 1.9), ey - ery * 1.9, ez + 0.004, 0.006, 0.006, "metal");
        B.taper("glass_temple", "head", sg * (ex + erx * 1.9), ey + ery * 1.2, ez, sg * rx * 0.98, ey + ery * 1.0, -0.05 * rz, 0.005, 0.005, "metal");
      }
      B.taper("glass_bridge", "head", -erx * 1.0, ey + ery * 1.0, ez + 0.004, erx * 1.0, ey + ery * 1.0, ez + 0.004, 0.006, 0.006, "metal");
    }
  }
  // ---- pelo
  const bool hatcovers = O.hat == "helmet" || O.hat == "miner" || O.hat == "hood" || O.hat == "wizard" || O.hat == "crown" || O.hat == "cap" || O.hat == "straw" || O.hat == "beret" || O.hat == "bandana";
  (void)hatcovers;
  const bool hair_on = hs_ != "bald";
  auto hair_cap = [&](double up, double back, double sc, double ysc) {
    B.ell("hair", "head", 0, Cy + up * ry, -back * rz, rx * (1.045 * sc), ry * ysc, rz * (1.04 * sc), "hair");
  };
  if (hair_on && md && !hair_covered && hs_ != "mohawk" && hs_ != "curly" && hs_ != "buzz") {
    // casquete alto y retrasado (deja la frente libre) y patillas que enmarcan la cara
    B.ell("hair", "head", 0, Cy + 0.44 * ry, -0.22 * rz, rx * 1.09, ry * 0.72, rz * 1.02, "hair");
    for (int sg : {1, -1}) B.ell("sideburn", "head", sg * rx * 0.90, Cy + 0.02 * ry, -0.12 * rz, 0.20 * rx, 0.46 * ry, 0.50 * rz, "hair");
  }
  if (hair_on) {
    if (hs_ == "buzz") hair_cap(0.30, 0.05, 1.0, 0.80);
    else if (hs_ == "curly") {
      hair_cap(0.26, 0.12, 1.12, 0.88);
      for (int i = 0; i < 7; i++) {
        const double a = (double)i / 7.0 * 2.0 * kPi;
        B.ell("curl", "head", std::cos(a) * rx * 0.95, Cy + (rd_ ? 0.55 : 0.45) * ry + 0.18 * ry * std::sin(a * 2), std::sin(a) * rz * 0.9 - (rd_ ? 0.3 : 0.1) * rz, 0.28 * rx, 0.24 * ry, 0.28 * rz, "hair");
      }
      B.ell("curl", "head", 0, Cy + 1.0 * ry, -0.1 * rz, 0.4 * rx, 0.22 * ry, 0.4 * rz, "hair");
    } else {
      if (!md || hs_ == "mohawk") hair_cap(0.40, 0.12, 1.0, 0.74);
      if (hs_ == "short" || hs_ == "messy" || hs_ == "ponytail" || hs_ == "bun" || hs_ == "braids" || hs_ == "pigtails")
        B.ell("hair_nape", "head", 0, Cy + 0.1 * ry, -0.34 * rz, rx * 1.02, ry * 0.62, rz * 0.70, "hair");
      if (hs_ == "messy") {
        for (int i = 0; i < 5; i++) {
          const double a = -1.0 + 0.5 * i;
          B.taper("spike", "head", a * rx * 0.55, Cy + 0.80 * ry, 0.05 * rz * (i % 2 ? 1 : -1), a * rx * 0.85, Cy + 1.28 * ry, 0.12 * rz * (i % 2 ? 1 : -1), 0.20 * rx, 0.02 * rx, "hair");
        }
      }
      if (hs_ == "bob") {
        B.ell("hair_back", "head", 0, Cy - 0.32 * ry, -0.28 * rz, rx * 1.12, ry * 0.78, rz * 0.82, "hair");
        for (int sg : {1, -1}) B.ell("hair_side", "head", sg * rx * 0.94, Cy - 0.32 * ry, -0.08 * rz, 0.18 * rx, ry * 0.58, rz * 0.62, "hair");
      }
      if (hs_ == "long" || hs_ == "braids") {
        const double drop = std::fmin((sy - 0.03 - (headbone_y)) , 0.34) ;
        B.ell("hair_back", "head", 0, Cy - 0.55 * ry - (hs_ == "long" ? 0.4 * drop : 0.1 * drop), -0.30 * rz, rx * 1.06, ry * 0.78 + (hs_ == "long" ? 0.55 * drop : 0.0), rz * 0.80, "hair");
        if (hs_ == "long")
          for (int sg : {1, -1}) B.ell("hair_side", "head", sg * rx * 0.98, Cy - 0.40 * ry - 0.2 * drop, -0.10 * rz, 0.16 * rx, ry * 0.52 + 0.35 * drop, rz * 0.60, "hair");
      }
      if (hs_ == "ponytail") {
        B.ell("tie", "hairtail", 0, 0.0, 0.0, 0.07 * rx, 0.07 * rx, 0.07 * rx, "trim");
        B.taper("tail", "hairtail", 0, 0.0, -0.01, 0, -0.30 * ry - 0.14, -0.06, 0.10 * rx, 0.045 * rx, "hair");
      } else if (hs_ == "pigtails") {
        for (int sg : {1, -1}) {
          B.ell("tie", "hairtail", sg * rx * 0.88, 0.0, 0.0, 0.065 * rx, 0.065 * rx, 0.065 * rx, "trim");
          B.taper("tail", "hairtail", sg * rx * 0.88, 0.0, -0.01, sg * rx * 1.05, -0.28 * ry - 0.14, -0.04, 0.10 * rx, 0.05 * rx, "hair");
        }
      } else if (hs_ == "braids") {
        for (int sg : {1, -1}) {
          B.taper("braid", "hairtail", sg * rx * 0.75, 0.0, 0.0, sg * rx * 0.85, -0.30 * ry - 0.2, 0.01, 0.075 * rx, 0.05 * rx, "hair");
          B.ell("tie", "hairtail", sg * rx * 0.85, -0.30 * ry - 0.2, 0.01, 0.07 * rx, 0.05 * rx, 0.07 * rx, "trim");
        }
      } else if (hs_ == "bun") {
        B.ell("bun", "head", 0, Cy + 0.98 * ry, -0.40 * rz, 0.34 * rx, 0.28 * ry, 0.34 * rx, "hair");
      } else if (hs_ == "mohawk") {
        for (int i = 0; i < 5; i++) {
          const double z = -0.60 + 0.30 * i;
          B.ell("mohawk", "head", 0, Cy + 0.98 * ry + 0.18 * ry * (1.0 - std::fabs(z) * 0.9), z * rz, 0.15 * rx, 0.30 * ry, 0.22 * rz, "hair");
        }
      }
    }
  }
  // vello facial
  if (rd_ && O.facial != "none") {
    // barba por debajo de la línea de los ojos; el vello menor no se lee a este tamaño
    if (O.facial == "beard" || O.facial == "long_beard")
      B.ell("beard", "head", 0, Cy - 0.82 * ry, 0.30 * rz, rx * 0.80, 0.34 * ry, rz * 0.74, "hair");
    if (O.facial == "long_beard") B.taper("beard_long", "head", 0, Cy - 0.9 * ry, rz * 0.66, 0, Cy - 1.5 * ry, rz * 0.82, 0.55 * rx, 0.20 * rx, "hair");
  } else if (O.facial != "none") {
    const std::string& f = O.facial;
    if (f == "stubble") B.ell("stubble", "head", 0, Cy - 0.50 * ry, 0.08 * rz, rx * 0.90, 0.45 * ry, rz * 0.90, "hair");
    if (f == "mustache" || f == "goatee" || f == "beard" || f == "long_beard")
      B.ell("mustache", "head", 0, Cy - 0.34 * ry, rz * 0.90, 0.40 * rx, 0.09 * ry, 0.16 * rz, "hair");
    if (f == "goatee") B.ell("goatee", "head", 0, Cy - 0.82 * ry, rz * 0.72, 0.20 * rx, 0.22 * ry, 0.22 * rz, "hair");
    if (f == "beard" || f == "long_beard") B.ell("beard", "head", 0, Cy - 0.62 * ry, 0.12 * rz, rx * 0.93, 0.50 * ry, rz * 0.90, "hair");
    if (f == "long_beard") B.taper("beard_long", "head", 0, Cy - 0.80 * ry, rz * 0.62, 0, Cy - 1.4 * ry - 0.10, rz * 0.82, 0.62 * rx, 0.20 * rx, "hair");
  }
  // sombreros
  if (O.hat != "none") {
    B.mat("hat", O.c_hat);
    B.mat("hat2", O.c_trim);
    if (md) {   // a 48: metal más oscuro (no parece pelo blanco) y cinta de paja en cuero
      if (O.hat == "helmet" || O.hat == "miner") {
        Json a = Json::array();
        for (const Rgb& c : ramp_colors(B.mats.get("hat"))) a.push(hex_string(c));
        B.mats.set("hat", with_value(a, 0.52));
      }
      if (O.hat == "straw") B.mat("hat2", "c_leather");
    }
    if (full && (O.hat == "helmet" || O.hat == "miner") && eq->material != "iron" && eq->material != "wood")
      B.mats.set("hat", persona_material_ramp(eq->material));
    const std::string& h = O.hat;
    const double top_y = Cy + ry;
    // sombreros de lectura: casquete alto y retrasado, el ala nunca tapa la línea de los ojos
    auto dome = [&](const char* n, double r) { B.ell(n, "head", 0, Cy + 0.62 * ry, -0.12 * rz, rx * r, ry * 0.62, rz * r, "hat"); };
    if (rd_ && h == "cap") {
      dome("cap", 1.10);
      B.box("visor", "head", 0, Cy + 0.60 * ry, rz * 0.92, rx * 0.66, 0.030, 0.09, 0.012, "hat");
    } else if (rd_ && (h == "straw" || h == "wizard")) {
      const double bt = h == "straw" ? 1.55 : 1.50;
      B.frus("brim", "head", 0, Cy + 0.66 * ry, -0.20 * rz, 0, Cy + 0.80 * ry, -0.20 * rz, rx * bt, rx * (bt - 0.1), rz / rx, "hat");
      if (h == "straw") {
        B.ell("crown", "head", 0, top_y - 0.02 * ry, -0.16 * rz, rx * 0.92, ry * 0.46, rz * 0.92, "hat");
        B.frus("band", "head", 0, Cy + 0.80 * ry, -0.16 * rz, 0, Cy + 0.98 * ry, -0.16 * rz, rx * 0.98, rx * 0.94, rz / rx, "hat2");
      } else {
        B.taper("cone", "head", 0, Cy + 0.75 * ry, -0.2 * rz, 0.2 * rx, Cy + 2.0 * ry, -0.4 * rz, rx * 0.95, 0.12 * rx, "hat");
        B.taper("tip", "head", 0.2 * rx, Cy + 1.95 * ry, -0.4 * rz, 0.75 * rx, Cy + 2.15 * ry, -0.6 * rz, 0.16 * rx, 0.08 * rx, "hat");
        B.frus("wband", "head", 0, Cy + 0.78 * ry, -0.2 * rz, 0, Cy + 1.04 * ry, -0.22 * rz, rx * 0.98, rx * 0.84, rz / rx, "hat2");
      }
    } else if (rd_ && h == "hood") {
      B.ell("hood", "head", 0, Cy + 0.12 * ry, -0.34 * rz, rx * 1.22, ry * 1.08, rz * 1.02, "hat");
      B.ell("hood_top", "head", 0, Cy + 0.60 * ry, -0.08 * rz, rx * 1.14, ry * 0.58, rz * 1.06, "hat");
      B.ell("cowl", "spine", 0, Ys(sy + 0.02), -0.015, ch_hw * 1.0, 0.07, ch_hz * 1.05, "hat");
    } else if (rd_ && (h == "helmet" || h == "miner")) {
      dome("helmet", 1.14);
      B.frus("helm_rim", "head", 0, Cy + 0.44 * ry, -0.10 * rz, 0, Cy + 0.60 * ry, -0.10 * rz, rx * 1.22, rx * 1.18, rz / rx, h == "helmet" ? "hat2" : "hat");
      if (h == "helmet") B.ell("crest", "head", 0, top_y + 0.20 * ry, -0.1 * rz, 0.17 * rx, 0.24 * ry, 0.8 * rz, "hat2");
      else B.ell("lamp", "head", 0, Cy + 0.80 * ry, rz * 0.92, 0.26 * rx, 0.22 * ry, 0.18 * rz, "gold");
    } else if (h == "cap") {
      B.ell("cap", "head", 0, Cy + 0.30 * ry, -0.02 * rz, rx * 1.07, ry * 0.86, rz * 1.07, "hat");
      B.box("visor", "head", 0, Cy + 0.26 * ry, rz * 1.04, rx * 0.68, 0.012, 0.075 * Hh + 0.02, 0.006, "hat", 12, 0, 0);
    } else if (h == "straw") {
      B.frus("brim", "head", 0, top_y - 0.20 * ry, 0, 0, top_y - 0.17 * ry, 0, rx * 1.75, rx * 1.68, rz / rx * 1.02, "hat");
      B.ell("crown", "head", 0, top_y + 0.04 * ry, 0, rx * 1.02, ry * 0.42, rz * 1.02, "hat");
      B.frus("band", "head", 0, top_y - 0.12 * ry, 0, 0, top_y + 0.02 * ry, 0, rx * 1.04, rx * 1.03, rz / rx, "hat2");
    } else if (h == "hood") {
      B.ell("hood", "head", 0, Cy + 0.18 * ry, -0.12 * rz, rx * 1.16, ry * 1.07, rz * 1.12, "hat");
      B.ell("cowl", "spine", 0, Ys(sy + 0.02), -0.015, ch_hw * 0.95, 0.07, ch_hz * 1.05, "hat");
    } else if (h == "beret") {
      B.ellr("beret", "head", 0.14 * rx, Cy + 0.80 * ry, -0.05 * rz, rx * 1.28, ry * 0.34, rz * 1.22, 0, 0, -10, "hat");
      B.ell("stem", "head", 0.14 * rx, Cy + 1.14 * ry, -0.05 * rz, 0.06 * rx, 0.1 * ry, 0.06 * rx, "hat");
    } else if (h == "helmet") {
      B.ell("helmet", "head", 0, Cy + 0.26 * ry, -0.02 * rz, rx * 1.12, ry * 0.92, rz * 1.12, "hat");
      B.frus("helm_rim", "head", 0, Cy + 0.30 * ry, 0, 0, Cy + 0.42 * ry, 0, rx * 1.14, rx * 1.11, rz / rx * 1.0, "hat");
      B.box("nasal", "head", 0, Cy + 0.0 * ry, rz * 1.04, 0.022, 0.30 * ry, 0.01, 0.004, "hat");
      B.ell("crest", "head", 0, top_y + 0.10 * ry, 0, 0.05 * rx, 0.18 * ry, 0.7 * rz, "hat2");
    } else if (h == "miner") {
      B.ell("helmet", "head", 0, Cy + 0.30 * ry, -0.02 * rz, rx * 1.10, ry * 0.88, rz * 1.10, "hat");
      B.frus("helm_rim", "head", 0, Cy + 0.33 * ry, 0, 0, Cy + 0.45 * ry, 0, rx * 1.20, rx * 1.12, rz / rx * 1.0, "hat");
      B.ell("lamp", "head", 0, Cy + 0.58 * ry, rz * 1.04, 0.15 * rx, 0.14 * ry, 0.10 * rz, "gold");
    } else if (h == "bandana") {
      B.frus("bandana", "head", 0, Cy + 0.40 * ry, 0, 0, Cy + 0.74 * ry, 0, rx * 1.075, rx * 1.025, rz / rx * 1.0, "hat");
      B.ell("knot", "head", 0, Cy + 0.54 * ry, -rz * 1.1, 0.14 * rx, 0.14 * ry, 0.12 * rz, "hat");
      B.taper("knot_tail", "head", 0, Cy + 0.5 * ry, -rz * 1.1, 0.04 * rx, Cy + 0.1 * ry, -rz * 1.2, 0.09 * rx, 0.04 * rx, "hat");
    } else if (h == "crown") {
      B.frus("crown", "head", 0, Cy + 0.62 * ry, 0, 0, Cy + 0.92 * ry, 0, rx * 0.98, rx * 1.04, rz / rx, "hat");
      for (int i = 0; i < 5; i++) {
        const double a = (double)i / 5.0 * 2.0 * kPi;
        B.taper("tine", "head", std::cos(a) * rx * 1.0, Cy + 0.90 * ry, std::sin(a) * rz * 1.0, std::cos(a) * rx * 1.04, Cy + 1.22 * ry, std::sin(a) * rz * 1.04, 0.14 * rx, 0.03 * rx, "hat");
      }
      B.ell("gem", "head", 0, Cy + 0.78 * ry, rz * 1.04, 0.10 * rx, 0.10 * ry, 0.06 * rz, "hat2");
    } else if (h == "wizard") {
      B.frus("brim", "head", 0, Cy + 0.58 * ry, 0, 0, Cy + 0.64 * ry, 0, rx * 1.85, rx * 1.78, rz / rx, "hat");
      B.taper("cone", "head", 0, Cy + 0.60 * ry, 0, 0.14 * rx, Cy + 2.3 * ry, -0.18 * rz, rx * 1.05, 0.06 * rx, "hat");
      B.taper("tip", "head", 0.14 * rx, Cy + 2.2 * ry, -0.18 * rz, 0.55 * rx, Cy + 2.55 * ry, -0.42 * rz, 0.10 * rx, 0.02 * rx, "hat");
      B.frus("wband", "head", 0, Cy + 0.60 * ry, 0, 0, Cy + 0.82 * ry, 0, rx * 1.05, rx * 0.96, rz / rx, "hat2");
    }
  }

  // ---- detalles de píxel (base 48): cara, costuras, pliegues, mechones, hebillas y brillos
  if (md) {
    const std::vector<std::string> cloth = {"shirt", "shirt2", "jacket"}, legm = {"pants"};
    PCG32 dr((uint64_t)p.get("outfit_seed").as_int() * 31ULL + 5, fnv1a64("persona_detail"));
    const double px_m = 1.0 / 24.0;
    // --- cara: mismos ojos (1 x 2 px oscuros), cejas y boca
    const double ex = 1.5 * px_m, ey = Cy - 0.14 * ry;
    auto face_z = [&](double x, double y) {
      return 0.74 * rz * std::sqrt(std::fmax(0.05, 1.0 - (x / rx) * (x / rx) - ((y - Cy) / ry) * ((y - Cy) / ry)));   // algo hundido: en 3/4 y perfil cae dentro de la cara
    };
    for (int sg : {1, -1}) {
      const double z = face_z(ex, ey);
      B.det("head", sg * ex, ey, z, sg * 0.34, 0, 0.94, {}, {{0, 0, 2}, {0, 1, 2}}, "eye", true);
      if (brows > 0.05 || age > 12)
        B.det("head", sg * ex, ey, z, sg * 0.34, 0, 0.94, {"skin"}, {{0, -2, 1}, {sg, -2, 1}}, "hair", true);
      if (O.glasses)
        B.det("head", sg * ex, ey, z, sg * 0.34, 0, 0.94, {"skin", "hair"}, {{sg, 0, 1}, {sg, 1, 1}}, "metal", true);
    }
    B.det("head", 0, ey - 3.0 * px_m, face_z(0, ey - 3.0 * px_m), 0, 0, 1, {"skin"}, {{-1, 0, -2}, {0, 0, -2}}, nullptr, true);
    // --- mechones del pelo (posiciones por semilla, pegadas a la cabeza)
    if (hs_ != "bald") {
      static const double locks[][2] = {{0, 62}, {-55, 40}, {55, 40}, {25, 28}, {-25, 70}, {-100, 25}, {100, 25}, {-95, -8},
                                        {95, -8}, {150, 35}, {-150, 35}, {180, 12}, {140, -15}, {-140, -15}, {180, 55}};
      for (const auto& lk : locks) {
        const double az = (lk[0] + 16.0 * (dr.random() - 0.5)) * kDegToRad, el = (lk[1] + 10.0 * (dr.random() - 0.5)) * kDegToRad;
        const double nx = std::sin(az) * std::cos(el), ny = std::sin(el), nz = std::cos(az) * std::cos(el);
        const double x = nx * rx * 1.11, y = Cy + 0.44 * ry + ny * ry * 0.76, z = -0.22 * rz + nz * rz * 1.06;
        const int dir = dr.random() < 0.5 ? 1 : -1;
        if (lk[1] > 20) B.det("head", x, y, z, nx, ny, nz, {"hair"}, {{0, 0, 1}, {dir, 0, 1}, {dir, 1, 1}});
        else B.det("head", x, y, z, nx, ny, nz, {"hair"}, {{0, 0, -1}, {0, 1, -1}, {dir, 2, -1}});
      }
    }
    // --- sombrero: brillo del metal o trama
    if (O.hat == "helmet" || O.hat == "miner" || O.hat == "crown") {
      for (int sg : {1, -1})
        B.det("head", sg * rx * 0.62, Cy + 0.86 * ry, rz * 0.66, sg * 0.6, 0.4, 0.7, {"hat", "hat2", "metal"}, {{0, 0, 2}, {0, 1, 1}});
    } else if (O.hat == "straw") {
      for (int i = 0; i < 6; i++) {
        const double a = (i + 0.5) / 6.0 * 2.0 * kPi;
        B.det("head", std::cos(a) * rx * 1.2, Cy + 0.80 * ry, std::sin(a) * rz * 1.2 - 0.2 * rz, 0, 1, 0, {"hat"}, {{0, 0, -1}, {1, 0, -1}});
      }
    }
    // --- torso
    const double out_z = (layered ? infl : 0.0) + 0.012;
    const double z_ch = ch_hz + out_z, z_wa = wa_hz + out_z + 0.012 * belly;
    const bool collared = !bare && O.top != "tank" && !is_dress;
    const bool buttons = O.top == "jacket" || O.top == "coat" || O.top == "vest" || O.top == "shirt_long" || O.top == "shirt_short";
    const char* bright = value_of(B.mats.get("shirt")) > 0.62 ? "belt" : "shirt2";
    if (collared)
      B.det("spine", 0, Ys(sy - 0.035), z_ch, 0, 0, 1, cloth, {{-2, 0, 3}, {-1, 1, 3}, {0, 2, 2}, {1, 1, 3}, {2, 0, 3}}, bright);
    else if (O.top == "tank" || bare)   // pecho: sombra bajo los pectorales
      B.det("spine", 0, Ys(cy_ - 0.03), z_ch, 0, 0, 1, {"skin", "shirt"}, {{-3, 0, -1}, {-2, 0, -1}, {1, 0, -1}, {2, 0, -1}});
    if (buttons) {
      for (int i = 0; i < 3; i++)
        B.det("spine", 0, Ys(sy - 0.17 - 0.105 * i), i < 2 ? z_ch : z_wa, 0, 0, 1, cloth, {{0, 0, 3}}, "gold");
      B.det("spine", -1.0 * px_m, Ys(cy_ + 0.02), z_ch, 0, 0, 1, cloth, {{0, 0, -1}, {0, 1, -1}, {0, 2, -1}, {0, 3, -1}, {0, 4, -1}, {0, 5, -1}});
    }
    for (int sg : {1, -1}) {
      if (O.top == "jacket" || O.top == "coat" || O.top == "vest")   // bolsillos
        B.det("spine", sg * ch_hw * 0.52, Ys(waist_y + 0.085), z_wa, sg * 0.3, 0, 1, cloth, {{-1, 0, -2}, {0, 0, -2}, {1, 0, -2}, {0, 1, 1}});
      // pliegues del pecho hacia la axila y arrugas sobre el cinturón
      B.det("spine", sg * ch_hw * 0.62, Ys(cy_ + 0.01), z_ch * 0.9, sg * 0.5, 0, 0.87, cloth, {{0, 0, -1}, {-sg, 1, -1}});
      B.det("spine", sg * wa_hw * 0.55, Ys(waist_y + (sg > 0 ? 0.06 : 0.04)), z_wa, sg * 0.4, 0, 0.9, cloth, {{0, 0, -1}, {sg, 0, -1}});
      // costados y hombros por detrás
      B.det("spine", sg * ch_hw * 0.55, Ys(cy_ + 0.04), -z_ch * 0.92, sg * 0.3, 0, -1, cloth, {{0, 0, -1}, {-sg, 1, -1}, {-sg, 2, -1}});
      B.det("spine", sg * (wa_hw + out_z), Ys(waist_y + 0.10), 0, (double)sg, 0, 0, cloth, {{0, 0, -1}, {0, 1, -1}, {0, 2, -1}, {0, 3, -1}});
    }
    B.det("spine", 0, Ys(sy - 0.10), -z_ch, 0, 0, -1, cloth, {{0, 0, -1}, {0, 1, -1}, {0, 2, -1}, {0, 3, -1}, {0, 4, -1}, {0, 5, -1}, {0, 6, -1}});
    B.det("spine", 0, Ys(sy - 0.07), -z_ch, 0, 0, -1, cloth, {{-3, 0, 1}, {-2, 0, 1}, {2, 0, 1}, {3, 0, 1}});
    // hebilla y trabillas
    B.det("spine", 0, 0.0, wa_hz * 1.07 + 0.022, 0, 0, 1, {"belt", "gold"}, {{-1, 0, 4}, {0, 0, 4}, {-1, 1, 2}, {0, 1, 2}}, "gold");
    for (int sg : {1, -1}) {
      B.det("spine", sg * wa_hw * 0.70, 0.0, wa_hz * 0.80 + 0.03, sg * 0.6, 0, 0.8, {"belt"}, {{0, 0, -2}, {0, 1, -2}});
      B.det("spine", sg * wa_hw * 0.45, 0.0, -(wa_hz + 0.02), sg * 0.3, 0, -1, {"belt"}, {{0, 0, 2}});
    }
    // --- brazos
    const double slv = sleeve_up > 0 ? sleeve_infl : 0.0;
    for (const SideD& sd : sides) {
      const int sg = sd.sg;
      const std::string arm = std::string("arm_") + sd.s, fore = std::string("forearm_") + sd.s;
      if (sleeve_up > 0) {
        B.det(arm, sg * (uar + slv), -0.055, 0, (double)sg, 0, 0, cloth, {{-1, 0, -1}, {0, 0, -1}, {1, 0, -1}});
        B.det(arm, 0, -0.06, uar + slv + 0.008, 0, 0, 1, cloth, {{-1, 0, -1}, {0, 0, -1}});
      }
      if (sleeve_fa > 0) {
        for (int fz : {1, -1})
          B.det(fore, 0, -0.035, fz * (fa_r + slv + 0.008), 0, 0, (double)fz, cloth, {{-1, 0, -1}, {0, 0, -1}, {0, 1, 1}});
        B.det(fore, sg * (fa_r + slv), -0.05, 0, (double)sg, 0, 0, cloth, {{0, 0, -1}, {sg, 1, -1}});
      }
      // nudillos / separación del pulgar
      B.det(fore, 0, -FA - hand_c - 0.012, 0.040 * hs + 0.008, 0, 0, 1, {"skin", "gloves"}, {{0, 0, -1}, {0, 1, -1}});
    }
    // --- piernas y calzado
    for (const SideD& sd : sides) {
      const int sg = sd.sg;
      const std::string thb = std::string("thigh_") + sd.s, shb = std::string("shin_") + sd.s, ftb = std::string("foot_") + sd.s;
      for (int fz : {1, -1})
        B.det(shb, 0, -0.015, fz * (knee_r + 0.008), 0, 0, (double)fz, legm, {{-1, 0, -1}, {0, 0, -1}});
      B.det(thb, sg * (thigh_r + 0.004), -L1 * 0.22, 0, (double)sg, 0, 0, legm, {{0, 0, -1}, {0, 1, -1}, {0, 2, -1}, {0, 3, -1}, {0, 4, -1}});
      B.det(thb, sg * thigh_r * 0.3, -L1 * 0.22, thigh_r + 0.008, sg * 0.3, 0, 1, legm, {{-1, 0, -2}, {0, 0, -2}, {sg, 1, -2}});
      B.det(thb, sg * thigh_r * 0.3, -L1 * 0.15, -(thigh_r + 0.008), 0, 0, -1, legm, {{-1, 0, -2}, {0, 0, -2}, {-1, 1, 1}, {0, 1, 1}});
      if (O.foot == "boots" || O.foot == "shoes")
        B.det(ftb, 0, -ah * 0.35, 0.09 * foot_len, 0, 0.5, 0.87, {"shoes"}, {{0, 0, 2}, {-1, 0, 1}});
      if (O.foot == "boots")
        B.det(shb, 0, -L2 * 0.63, calf_r + 0.022, 0, 0, 1, {"shoes"}, {{-1, 0, 2}, {0, 0, 2}, {1, 0, 1}});
    }
    B.det("pelvis", 0, Yp(hip_y - 0.02), hi_hz + 0.01, 0, 0, 1, legm, {{0, 0, -2}, {0, 1, -2}, {0, 2, -2}});
    B.det("pelvis", 0, Yp(hip_y + 0.01), -(hi_hz + 0.01), 0, 0, -1, legm, {{0, 0, -2}, {0, 1, -2}, {0, 2, -2}});
    // --- faldones: pliegues verticales con su arista iluminada
    {
      double hem = 0, flare = 0;
      std::string m;
      if (is_robe) { hem = ah + 0.07; flare = 0.125 + 0.03 * wb; m = "shirt"; }
      else if (is_dress) { hem = hip_y - L1 - L2 * 0.12; flare = 0.10; m = "shirt"; }
      else if (O.bottom == "long_skirt") { hem = hip_y - L1 - L2 * 0.38; flare = 0.10; m = "pants"; }
      else if (O.bottom == "skirt") { hem = hip_y - L1 * 0.55; flare = 0.07; m = "pants"; }
      else if (O.top == "tunic") { hem = hip_y - L1 * 0.42; flare = 0.055; m = "shirt"; }
      else if (O.top == "coat") { hem = hip_y - L1 * 0.92; flare = 0.085; m = "jacket"; }
      if (!m.empty()) {
        for (int i = 0; i < 9; i++) {
          const double a = (i * 40.0 + 20.0 + 14.0 * (dr.random() - 0.5)) * kDegToRad;
          const double t = 0.55, r = lerpd(wa_hw + 0.014, hi_hw + flare, t) + 0.012, y = lerpd(waist_y, hem, t);
          const int len = std::max(2, (int)((waist_y - hem) * 24.0 * 0.35));
          std::vector<std::array<int, 3>> q;
          for (int j = 0; j < len; j++) q.push_back({0, j, -1});
          for (int j = 1; j < len; j++) q.push_back({1, j, 1});
          B.det("pelvis", std::sin(a) * r, Yp(y), std::cos(a) * r * 0.84, std::sin(a), 0, std::cos(a), {m}, q);
        }
      }
    }
    if (tabard)
      B.det("spine", 0, Ys(cy_ + 0.03), ch_hz + 0.04, 0, 0, 1, {"tabard"}, {{-1, 0, 4}, {0, 0, 4}, {-1, 1, 3}, {0, 1, 3}, {-2, 0, 2}, {1, 0, 2}}, "gold");
    if (O.hat == "miner")   // lámpara del casco
      B.det("head", 0, Cy + 0.80 * ry, rz * 1.06, 0, 0.3, 1, {"hat", "gold", "hat2"}, {{-1, 0, 4}, {0, 0, 4}, {-1, 1, 2}, {0, 1, 2}}, "gold");
    // --- delantal, capa y mochila
    if (O.apron) {
      const double az = ch_hz * 0.85 + 0.05 + 0.04 * belly;
      B.det("spine", 0, Ys(waist_y - 0.07), az, 0, 0, 1, {"apron"}, {{-3, 0, -2}, {-2, 0, -2}, {-1, 0, -2}, {0, 0, -2}, {1, 0, -2}, {2, 0, -2}, {-3, 1, -1}, {2, 1, -1}, {-3, 2, -1}, {2, 2, -1}});
      B.det("spine", 0, Ys(cy_ + 0.10), az, 0, 0, 1, {"apron"}, {{-2, 0, 1}, {-1, 0, 1}, {0, 0, 1}, {1, 0, 1}});
      for (int sg : {1, -1})
        B.det("spine", sg * ch_hw * 0.50, Ys(cy_ + 0.14), z_ch + 0.01, 0, 0, 1, {"apron"}, {{0, 0, 3}}, "gold");
    }
    if (has_cape && !full) {
      for (int sg : {1, -1})
        B.det("cape", sg * (sh_x + 0.05) * 0.45, -cape_len * 0.25, -0.035, 0, 0, -1, {"cloak"},
              {{0, 0, -1}, {0, 1, -1}, {0, 2, -1}, {0, 3, -1}, {sg, 4, -1}, {sg, 5, -1}, {sg, 6, -1}, {sg, 7, -1}, {sg, 8, -1}, {-sg, 2, 1}, {-sg, 3, 1}, {0, 4, 1}, {0, 5, 1}, {0, 6, 1}});
    }
    if (O.bag == "backpack") {
      B.det("spine", 0, Ys(cy_ + 0.06), -(ch_hz + 0.14), 0, 0, -1, {"belt", "bag"}, {{-1, 0, 4}, {0, 0, 4}, {-1, 1, 2}, {0, 1, 2}}, "gold");
      B.det("spine", 0, Ys(cy_ - 0.10), -(ch_hz + 0.14), 0, 0, -1, {"bag"}, {{-2, 0, -2}, {-1, 0, -2}, {0, 0, -2}, {1, 0, -2}});
    }
  }

  // ---- ensamblado
  Json out = Json::object();
  out.set("name", "persona");
  const double top_reach = std::fmax(Ht, (O.hat == "wizard" ? Ht + 0.22 : Ht) + 0.02);
  out.set("fit", rd((std::fmax(1.68, top_reach) + 0.04) * kU));
  out.set("bones", B.bones);
  out.set("parts", B.parts);
  out.set("materials", B.mats);
  if (md) out.set("pixel_details", B.details);
  Json sh_ = Json::object();
  sh_.set("rx", rd((sh_x + 0.075) * kU)); sh_.set("rz", rd(0.30 * kU));
  out.set("shadow", sh_);
  Json meta = Json::object();
  meta.set("real_height_m", rd(Ht));
  meta.set("units_per_m", kU);
  out.set("meta", meta);
  if (P_str(p, "lectura") == "auto") {   // la sesión la usa a 32 px o menos
    Json q = p;
    q.set("lectura", "si");
    Json v = Json::object();
    v.set("archetype", "persona");
    v.set("params", q);
    out.set("reading_variant", v);
  }
  Json an = Json::object();
  an.set("type", "biped"); an.set("pelvis", "pelvis"); an.set("chest", "spine"); an.set("head", "head");
  auto leg = [](const char* s) {
    Json l = Json::object();
    l.set("upper", std::string("thigh_") + s); l.set("lower", std::string("shin_") + s);
    l.set("foot", std::string("foot_") + s); l.set("side", s);
    return l;
  };
  auto arm = [](const char* s) {
    Json l = Json::object();
    l.set("upper", std::string("arm_") + s); l.set("lower", std::string("forearm_") + s); l.set("side", s);
    return l;
  };
  Json legs = Json::array(); legs.push(leg("l")); legs.push(leg("r"));
  Json arms = Json::array(); arms.push(arm("l"));
  {   // lectura: el brazo que lleva el bastón o la herramienta casi no se balancea (si no, el objeto gira por todo el cuerpo)
    Json r = arm("r");
    if (rd_ && O.held != "none" && O.held != "sword") r.set("swing", 0.2);
    arms.push(r);
  }
  an.set("legs", legs);
  an.set("arms", arms);
  an.set("build", rd(0.85 + 0.45 * build + 0.2 * belly + 0.1 * muscle));
  an.set("arm_len", rd(armL * kU));
  an.set("foot", rd(footf * std::pow(k, 0.5)));
  Json cloth = Json::array();
  auto cl = [&](const char* bn, double amp, double lag) {
    Json c = Json::object();
    c.set("bone", bn); c.set("amp", amp); c.set("lag", lag);
    cloth.push(c);
  };
  if (has_cape) cl("cape", O.cloak == "long" ? 9.0 : 6.0, 0.10);
  if (hair_tail) cl("hairtail", 7.0, 0.18);
  if (full && !has_cape) cl("cape", 6.0, 0.10);
  if (cloth.size() > 0) an.set("cloth", cloth);
  if (full) {
    const std::string& m = eq->main_hand;
    an.set("moves", "full");
    Json gw = Json::object(), gr = Json::object(), gs = Json::object();
    gw.set("lift_k", 0.27); gr.set("lift_k", 0.46);
    gs.set("walk", gw); gs.set("run", gr);
    an.set("gaits", gs);
    an.set("grip", (m == "staff" || m == "spear" || m == "hoe" || m == "torch") ? "long" : "blade");
  }
  out.set("animator", an);
  return out;
}

}  // namespace pm
