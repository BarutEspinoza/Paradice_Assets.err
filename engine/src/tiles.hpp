// © 2026 Byleem Codex.
// Sistema de tiles procedurales: texturas sin costuras, autotiles (blob de 47 / esquinas de 16), muros 3/4,
// tiles rompibles y plantillas de bioma. Ver catalog/README.md (sección "Tiles y biomas").
#pragma once
#include <map>
#include <memory>
#include <set>
#include <string>
#include <vector>
#include "archetypes.hpp"
#include "export.hpp"
#include "expr.hpp"
#include "json.hpp"
#include "palette.hpp"

namespace pm {

struct TileCatalog;

// Estilo de tiles "pixel" (opt-in): activo en el hilo mientras viva el ámbito (solo enciende, nunca apaga uno exterior).
bool tile_style_pixel();
struct TileStyleScope {
  explicit TileStyleScope(bool on);
  ~TileStyleScope();
  bool prev;
};

// ---------------------------------------------------------------- rampas
// Rampas propias de tiles (además de las del motor). Nombre -> colores de oscuro a claro.
std::vector<Rgb> tile_ramp(const std::string& name);
bool tile_ramp_exists(const std::string& name);
std::vector<std::string> tile_ramp_names();
std::vector<std::string> gen_names();   // generadores de textura disponibles

// ---------------------------------------------------------------- campo de píxeles (antes de resolver a color)
struct RampSet {
  std::vector<std::vector<Rgb>> ramps;
  std::vector<std::string> names;
  std::map<int, int> aged_;
  int add(const std::string& name);                                  // rampa por nombre (reutiliza el índice)
  int add_colors(const std::string& name, const std::vector<Rgb>& c);
  int aged(int id);                                                  // versión desgastada (desaturada) de una rampa
  std::vector<Rgb> palette() const;                                  // todos los colores sin duplicados, ordenados
};

struct Field {
  int w = 0, h = 0;
  std::vector<uint8_t> rid;      // índice de rampa (255 = transparente)
  std::vector<float> tone;       // 0..1 dentro de la rampa
  std::vector<float> gap;        // 1 = junta / grieta / hueco
  std::vector<float> edge;       // distancia al borde de la pieza (en tiles)
  std::vector<uint32_t> pid;     // identificador de pieza
  std::vector<uint8_t> alpha;    // 255 opaco; intermedios = sombra suave
  std::vector<uint8_t> keep;     // estilo pixel: 1 = píxel suelto intencionado (la limpieza no lo toca)
  void init(int W, int H);
  size_t at(int x, int y) const { return (size_t)y * (size_t)w + (size_t)x; }
  size_t wrap(int x, int y) const { return at(((x % w) + w) % w, ((y % h) + h) % h); }
};

// Ruido periódico en un dominio de W x H tiles (lattices enteros: todo es periódico con ese periodo).
struct Noise {
  int W = 1, H = 1;
  uint32_t seed = 0;
  double value(double u, double v, int fx, int fy, uint32_t salt = 0) const;               // 0..1
  double fbm(double u, double v, int fx, int fy, int oct, uint32_t salt = 0) const;        // 0..1
  bool tile_units = false;   // u, v en tiles (no normalizados): densidad por tile y periodo W x H (superbloques)
  struct Cell { double f1 = 0, f2 = 0; uint32_t id = 0, id2 = 0; double dx = 0, dy = 0; };
  Cell worley(double u, double v, int cx, int cy, double jitter, uint32_t salt = 0) const; // distancias en tiles
  double rnd(uint32_t a, uint32_t b = 0, uint32_t c = 0, uint32_t salt = 0) const;         // hash 0..1
};

struct TileWeather {
  double age = 0, moss = 0, dirt = 0, cracks = 0, damage = 0;
  bool any() const { return age > 0 || moss > 0 || dirt > 0 || cracks > 0 || damage > 0; }
};

// ---------------------------------------------------------------- receta de tile
struct TileParam {
  std::string id, label_es, type, group;
  double min = 0, max = 1, step = 0.01, def = 0;
  std::string def_str;
  std::vector<std::pair<std::string, std::string>> options;
};

struct TileRecipe {
  std::string id, label_es, category, source, kind;   // kind: tile | wall | rock | feature
  std::vector<std::string> tags;
  Json body;
  std::vector<TileParam> params;
  int frames = 1;       // >1: tile animado (clave "animation")
  double fps = 6;
  bool overlay = false; // con transparencia / no necesita ser continuo (rocas, escombros)
  bool resolved = false;
};

struct TileOut {
  std::vector<Image> frames;
  std::vector<Rgb> palette;       // paleta declarada (rampas usadas, incluidas las derivadas)
  int px = 16;
  double fps = 6;
};

// ---------------------------------------------------------------- autotiles
struct AutoTrim {
  std::string side = "a";       // "a" (dentro de A) | "b" (dentro de B)
  std::string dirs = "all";     // "all" o letras de lados "NESW" (basta que el borde mire a uno de ellos)
  std::string ramp;
  double width = 0.06;          // en tiles (mínimo 1 px)
  double offset = 0.0;          // distancia a la frontera donde empieza (en tiles)
  double tone = 0.5;            // 0..1 dentro de la rampa
  double jitter = 0.0;          // 0..1: variación irregular del ancho
  double fringe = 0.0;          // 0..1: probabilidad de los píxeles de flecos (lado b)
  int alpha = 255;              // <255: sombra translúcida
  int dither = 0;               // 1: tramado en cuadrícula
};
struct AutoSpec {
  std::string mode = "blob47";  // blob47 | corners16
  double inset = 0.28;          // distancia de la frontera al borde de la celda (en tiles)
  double noise = 0.06;          // amplitud del ruido en la frontera
  int noise_freq = 3;
  double round = 0.12;          // radio de las esquinas convexas
  bool b_transparent = false;   // B = nada (superposición)
  std::vector<AutoTrim> trims;
};

struct AutoCell {
  int mask = 0;                 // blob47: N=1,NE=2,E=4,SE=8,S=16,SW=32,W=64,NW=128 (bit = vecino de A); corners16: TL=1,TR=2,BL=4,BR=8
  int ax = 0, ay = 0;           // posición en el atlas (en tiles, sin contar los frames)
  std::vector<Image> frames;
};
struct AutoSet {
  AutoSpec spec;
  int px = 16, frames = 1, cols = 8, rows = 0;
  double fps = 6;
  std::vector<AutoCell> cells;  // en orden canónico (máscaras ascendentes)
  Image atlas;                  // cada tile ocupa 'frames' columnas contiguas
  std::vector<Image> b_frames;  // B completo (celda sin vecinos de A)
  std::vector<Rgb> palette;
  int index_of(int mask) const;
  // Tile de la celda (x,y) de un mapa de terrenos (1 = A). Devuelve el índice en 'cells'.
  int cell_for(const std::vector<uint8_t>& map, int mw, int mh, int x, int y, uint8_t outside = 0) const;
};

std::vector<int> blob47_masks();
int blob_normalize(int mask);
int blob_mask_at(const std::vector<uint8_t>& map, int mw, int mh, int x, int y, uint8_t outside);     // vecinos con valor 1
int corner_mask_at(const std::vector<uint8_t>& map, int mw, int mh, int x, int y, uint8_t outside);   // vértices (dual)
AutoSpec autospec_from_json(const Json& j);       // admite "style" con ajustes predefinidos
Json autospec_to_json(const AutoSpec& s);
// B vacío: b_frames puede estar vacío (spec.b_transparent). Las imágenes deben ser px x px.
AutoSet build_autoset(const AutoSpec& spec, const std::vector<Image>& a_frames, const std::vector<Image>& b_frames, int px,
                      uint64_t seed, double fps = 6);
// Nombres de los bits de emparejamiento de Godot (TileSet.CellNeighbor) para cada bit de la máscara.
const char* godot_peering_name(const std::string& mode, int bit_index);   // blob: 0=N,1=NE,2=E,3=SE,4=S,5=SW,6=W,7=NW

// ---------------------------------------------------------------- TileSet de Godot 4
struct TsTerrain { std::string name; Rgb color; };
struct TsTile {
  int ax = 0, ay = 0;
  int terrain = -1;                 // terreno central (-1 = ninguno)
  std::vector<int> bits;            // 8 (blob) o 4 (corners) valores de terreno (-1 = vacío), en orden N,NE,E,SE,S,SW,W,NW / TL,TR,BL,BR
  bool solid = false;
  int frames = 1;
  std::string note;
};
struct TsSource {
  std::string png;                  // nombre de archivo (relativo a res_path)
  int px = 16, w = 0, h = 0;
  double fps = 6;
  std::string mode = "blob47";      // modo de terreno de los tiles con bits
  std::vector<TsTile> tiles;
};
std::string godot_tileset_tres(const std::vector<TsSource>& sources, const std::vector<TsTerrain>& terrains,
                               const std::string& res_path, int px, bool physics);
// Lee los bits de un .tres generado: devuelve {source, "x:y"} -> mapa "nombre_bit" -> terreno (para pruebas).
struct TresTile { int source = 0, ax = 0, ay = 0, terrain = -1, terrain_set = -1; std::map<std::string, int> bits; };
std::vector<TresTile> parse_godot_tileset_tres(const std::string& text);

// ---------------------------------------------------------------- muros 3/4
struct WallPieces {
  int px = 16, height = 1;                         // altura del frente en tiles
  AutoSet caps;                                    // tapa: blob47 sobre la huella del muro (alfa)
  // Frentes: [tipo de fila][izquierda][derecha], extremo: 0 = continúa, 1 = abierto (suelo), 2 = pegado a otro muro
  std::vector<std::string> row_kinds;              // "only" | "top" | "mid" | "bottom"
  std::map<std::string, Image> face;               // clave "kind:L:R"
  std::map<std::string, std::vector<Image>> features;   // nombre -> imágenes (una por fila, de arriba abajo)
  std::map<std::string, std::string> feature_label;
  Image shadow;                                    // franja de sombra sobre el suelo, bajo el frente
  std::vector<Rgb> palette;
};
WallPieces build_wall(const TileCatalog& cat, const std::string& recipe_id, const Json& overrides, uint64_t seed, int px,
                      int height);
std::vector<std::string> wall_feature_names();      // todos los tipos de ornamento disponibles
bool wall_feature_exists(const std::string& n);

// ---------------------------------------------------------------- tiles rompibles
struct Breakable {
  std::vector<Image> stages;       // 0 = intacto ... 3 = casi roto (grietas crecientes)
  Image rubble;                    // escombros (vacío si no hay receta)
  std::vector<Image> shatter;      // tira de rotura (trozos con gravedad, giro y desvanecimiento)
  std::vector<Rgb> palette;
};
// Tira de rotura de una imagen: u=0 intacto; el último frame solo deja polvo. Solo mueve píxeles existentes (paleta cerrada).
std::vector<Image> shatter_strip(const Image& tile, int frames, uint32_t seed);

// ---------------------------------------------------------------- catálogo de tiles y biomas
struct BiomeState {
  std::string id, label_es;
  Json weathering = Json::object();    // age/moss/dirt/cracks/damage (se pisan sobre los de cada receta)
  Json swaps = Json::object();         // rol/ornamento -> sustituto
  double rubble = 0;                   // 0..1 fracción de muro derruido y escombros en el mapa de ejemplo
  double broken = 0;                   // probabilidad de ventanas rotas
};
struct Biome {
  std::string id, label_es, source;
  std::vector<std::string> tags;
  Json body;
  std::vector<BiomeState> states;
};

// ---------------------------------------------------------------- entradas de tile (hito 5b)
// Preset con nombre de una receta de tile/muro, un ornamento de muro o una pareja de autotile (catalog/tile_entries/<categoría>/*.json).
struct TileEntry {
  std::string id, label_es, category, source;
  std::string kind;          // etiqueta de clasificación (floor, liquid, wall, feature, pair, roof, cliff...)
  std::string type;          // qué se construye: tile | wall | feature | pair | rails
  std::string recipe;        // receta escrita en la entrada ("" en las parejas)
  std::string eff_recipe;    // receta que se renderiza (la oculta "~id" si la entrada modifica gen/wall/animation)
  std::vector<std::string> tags;
  Json params = Json::object();      // valores fijos (incluye age/moss/dirt/cracks/damage)
  Json variation = Json::object();   // parámetro -> [min,max] | ["a","b"] | [n1,n2,n3]
  Json overrides = Json::object();   // gen / wall / animation que se fusionan sobre la receta
  std::string feature;               // ornamento de muro (type = feature)
  int height = 0;                    // altura del muro (0 = la de la receta)
  std::vector<std::string> pair;     // [A, B] (entradas o recetas; B puede ser "none")
  std::string style;                 // estilo de autotile de la pareja
  Json spec = Json::object();        // ajustes de autotile (mode, inset, noise, trim_ramp, trims...)
  bool has_seed = false;
  uint64_t seed = 0;                 // sal fija opcional
  std::string note;
};

// Piezas de vía (4 conexiones N=1,E=2,S=4,W=8): 16 imágenes con alfa que encajan entre sí.
struct RailSet {
  int px = 16;
  std::vector<Image> pieces;         // índice = máscara
  Image atlas;                       // 4x4
  std::vector<Rgb> palette;
};

// Resultado de construir una entrada
struct EntryBuild {
  std::string type;                  // tile | wall | feature | pair | rails
  TileOut tile;
  WallPieces wall;
  AutoSet autoset;
  RailSet rails;
  int height = 0;
  std::string feature;
  std::vector<Rgb> palette;
  Json params;                       // valores resueltos (receta + variación + cambios)
  bool overlay = false;
};

struct PackTile {
  std::string name;
  int source = 0, ax = 0, ay = 0;      // en tiles del atlas
  int w = 1, h = 1;                    // tamaño en tiles
};
struct PackSource {
  std::string name;
  Image atlas;
  std::vector<PackTile> tiles;
  int frames = 1;
  double fps = 6;
};
// ---------------------------------------------------------------- transiciones orgánicas y detalles sueltos (opt-in)
// Rejilla dual: la pieza del vértice (vx, vy) se dibuja desplazada medio tile y su máscara son las 4 celdas vecinas
// (TL=1, TR=2, BL=4, BR=8). Cada capa se dibuja sobre las de rango inferior con borde irregular propio.
struct OrganicLayer {
  std::string role;                 // floor, floor_alt, path, water, edge
  std::string edge = "soft";        // grass | soft | hard | liquid
  std::vector<Image> super;         // superbloque de period x period tiles (una imagen por frame): variantes sin costuras
  Image atlas;                      // 16 máscaras (columnas) x period*period posiciones (filas); vacío en la capa base
  double amp = 0.2, fine = 0.07, bias = 0;
};
struct ScatterRule {
  std::string kind;
  std::vector<std::string> on;      // roles donde puede caer
  std::string near;                 // "" | edge | water | wall | stump | rock
  std::vector<Rgb> colors;
  double density = 0.1;             // elementos por tile
  double radius = 1.0;              // alcance de 'near' en tiles
  double boost = 3.0;               // multiplicador cerca de 'near'
  double cluster = 0.5;             // 0 = uniforme, 1 = solo en manchas
  bool only = false;                // solo cerca de 'near'
  int variants = 10;
};
struct Organic {
  bool on = false;
  int period = 8;
  std::vector<OrganicLayer> layers;   // de abajo arriba
  Image shore;                        // orilla (espuma y agua somera), 16 x period*period; vacío si la base no es líquida
  std::vector<Image> inner;           // superbloque del suelo interior
  std::vector<ScatterRule> scatter;
  int stumps = 0;                     // tocones de ejemplo (atraen raíces, hojas y setas)
  uint64_t seed = 1;
};
struct TilePack;
struct TileCatalog;
struct Biome;
// Construye las capas, los atlas y las reglas (lo llama build_pack si el catálogo pide transiciones orgánicas).
void build_organic(const TileCatalog& cat, const Biome& bio, TilePack& p, uint64_t seed, const std::vector<std::string>& roles,
                   const std::vector<std::string>& recipes, const std::vector<Json>& params, const std::vector<uint64_t>& seeds);
// Compone el suelo de un mapa: 'cell' es el índice de capa de cada celda. owner (opcional) recibe la capa visible por píxel.
Image organic_ground(const TilePack& p, const std::vector<int>& cell, int mw, int mh, int frame, std::vector<uint8_t>* owner);
// Reparte los detalles sobre 'im'. blocked/interior por celda; rocks/stumps en píxeles.
void scatter_details(Image& im, const TilePack& p, const std::vector<uint8_t>& owner, const std::vector<uint8_t>& blocked,
                     const std::vector<uint8_t>& interior, int mw, int mh, const std::vector<std::pair<int, int>>& rocks,
                     const std::vector<std::pair<int, int>>& stumps, uint64_t seed);
std::vector<std::string> scatter_kinds();
Image scatter_sprite(const std::string& kind, int variant, int px, uint64_t seed, const std::vector<Rgb>& colors);
Image scatter_sheet(int px, uint64_t seed, int variants, int scale);
void export_organic(const TilePack& p, const std::string& dir, const std::string& base);
// Tamaños de tile admitidos (24 px = 1 m a la resolución base 48).
inline bool tile_px_ok(int px) { return px == 16 || px == 24 || px == 32 || px == 64; }

struct TilePack {
  std::string biome, state;
  int px = 16;
  std::vector<PackSource> sources;
  std::vector<TsSource> ts_sources;
  std::vector<TsTerrain> terrains;
  std::vector<std::string> terrain_roles;
  std::map<std::string, AutoSet> autos;           // por rol: floor_alt, path, water, edge, wall_cap...
  std::map<std::string, Image> singles;           // tiles sueltos por nombre (suelo, rocas, escombros...)
  std::map<std::string, std::vector<Image>> anims;   // tiles animados por nombre
  std::map<std::string, std::vector<Image>> strips;  // tiras de varias imágenes (etapas de rotura, etc.)
  WallPieces wall;
  bool has_wall = false;
  double st_rubble = 0, st_broken = 0, st_cracks = 0;       // del estado de conservación (para el mapa de ejemplo)
  Json st_swaps = Json::object();
  std::map<std::string, std::string> feature_roles;         // window/window2/door/torch/banner/pillar -> ornamento
  std::map<std::string, double> decor_density;
  std::vector<std::string> prop_categories, prop_tags;
  std::vector<Rgb> palette;
  Json meta = Json::object();
  double seconds = 0;
  Organic organic;
};

BiomeState biome_default_state(const std::string& id);   // nuevo | gastado | musgoso | ruinas

struct TileCatalog {
  mutable std::map<std::string, TileRecipe> recipes;
  std::vector<std::string> recipe_order;
  std::map<std::string, Biome> biomes;
  std::vector<std::string> biome_order;
  mutable std::map<std::string, TileEntry> entries;
  std::vector<std::string> entry_order;
  std::vector<std::pair<std::string, std::string>> load_issues;   // errores de carga de entradas (dónde, mensaje)
  mutable std::map<std::string, std::string> entry_errors;        // entradas que no se pueden construir (id -> mensaje con archivo:id)
  mutable bool entries_ready = false;
  bool pixel = false;                                             // estilo "pixel" (o "style":"pixel" en el bioma)
  bool organic = false;                                           // transiciones orgánicas y detalles (--transitions organic)
  int jobs = 0;                                                   // hilos de la validación (0 = automático; solo nativo)

  void load_dir(const std::string& root);      // root/tiles/**.json y root/biomes/*.json
  void add_recipes_json(const std::string& text, const std::string& source, const std::string& default_category = "");
  void add_biomes_json(const std::string& text, const std::string& source);
  const TileRecipe& recipe(const std::string& id) const;
  const Biome& biome(const std::string& id) const;
  const TileEntry& entry(const std::string& id) const;
  bool has_entry(const std::string& id) const { return entries.count(id) > 0; }
  bool has_recipe(const std::string& id) const { return recipes.count(id) > 0; }

  Json schema(const std::string& id) const;                                   // parámetros (formato de pm_catalog_entry_schema)
  Json normalize(const std::string& id, const Json& values) const;            // completos y acotados
  Json list_json(const std::string& category) const;
  Json biomes_json() const;

  // Una textura (todos los frames). ox/oy desplazan el origen de muestreo (pruebas de continuidad).
  TileOut render(const std::string& id, const Json& overrides, uint64_t seed, int px, int ox = 0, int oy = 0, double t_offset = 0) const;
  // Superbloque de period x period tiles (variantes sin costuras entre sí), periódico en period.
  TileOut render_super(const std::string& id, const Json& overrides, uint64_t seed, int px, int period) const;
  // Autotile: A sobre B (b_id vacío = transparente).
  AutoSet autotile(const std::string& a_id, const std::string& b_id, const Json& a_over, const Json& b_over, const Json& spec,
                   uint64_t seed, int px) const;
  // Etapas de rotura (4), escombros (rubble_id puede ser "") y tira de shatter de una receta de tile, roca o muro.
  Breakable breakable(const std::string& id, const Json& overrides, const std::string& rubble_id, uint64_t seed, int px, int shatter_frames = 6) const;
  // Paquete completo de un bioma en un estado.
  TilePack build_pack(const std::string& biome, const std::string& state, int px, uint64_t seed) const;
  Json validate(int* errors = nullptr) const;   // construye todo a 16/24/32/64 y estados

  // ---- entradas de tile
  // collect = true: los errores de estructura de cada entrada se anotan en load_issues y se sigue; false: se lanza el primero.
  void add_entries_json(const std::string& text, const std::string& source, const std::string& default_category = "", bool collect = false);
  Json entries_list_json(const std::string& category, bool recursive) const;     // [{id,label_es,recipe,kind,type,category,tags}]
  Json entries_categories_json() const;                                          // [{path,count}]
  Json entry_info(const std::string& id) const;
  Json entry_schema(const std::string& id) const;                                // parámetros de la receta con los valores de la entrada
  Json entry_params(const std::string& id, const Json& overrides, bool has_seed, uint64_t seed) const;   // preset + variación + cambios
  Json entry_raw_params(const std::string& id, uint64_t seed) const;             // solo lo declarado (preset + variación), sin completar
  // Construye la entrada: ox/oy desplazan el origen de muestreo y t_offset el bucle (pruebas de continuidad).
  EntryBuild entry_build(const std::string& id, const Json& overrides, uint64_t seed, int px, int ox = 0, int oy = 0, double t_offset = 0) const;
  Image entry_swatch(const EntryBuild& b, int frame = 0) const;                   // 2x2 de tiles / muro con tapa / mini mapa de la pareja
  Image entries_sheet(const std::string& category, int px, uint64_t seed, int scale, int cols) const;   // hoja de contacto con etiquetas
  void entries_prepare() const;                                                  // resuelve recetas ocultas y comprueba referencias
  void validate_entries(Json& issues, int& errors, int& warnings, int& builds) const;
};

// Utilidades de imagen y exportación
Image tile_sheet(const std::vector<Image>& tiles, int cols, int scale, int pad);   // hoja de contacto sobre fondo ajedrezado
Image composite_over(const Image& dst, const Image& src, int x, int y);            // src sobre dst (alfa)
void blit_over(Image& dst, const Image& src, int x, int y);
Image upscale(const Image& im, int s);
Image checker_bg(int w, int h, int cell);
std::vector<uint8_t> encode_gif(const std::vector<Image>& frames, int delay_cs);   // GIF animado (paleta global de hasta 255 colores)
void export_pack(const TilePack& p, const std::string& dir, const std::string& res_path);
Image preview_map(const TilePack& p, uint64_t seed, int mw = 24, int mh = 16);
// Comprobaciones usadas por validate y las pruebas: devuelven "" si todo va bien.
std::string check_autoset_edges(const AutoSet& a);          // la columna de borde solo depende de los bits que la tocan
std::string check_palette(const std::vector<Image>& imgs, const std::vector<Rgb>& pal);
std::vector<Image> preview_map_frames(const TilePack& p, uint64_t seed, int mw = 24, int mh = 16);   // animación del agua
Image wall_sheet(const WallPieces& w);
// Texto pequeño (fuente 3x5, mayúsculas sin tildes) para hojas etiquetadas
void draw_text(Image& im, int x, int y, const std::string& text, int scale, const Rgb& color);
int text_width(const std::string& text, int scale);
std::string text_fold(const std::string& utf8);   // quita tildes y pasa a mayúsculas ASCII
// Vías: 16 piezas (máscara de vecinos N=1,E=2,S=4,W=8) de una receta con generador "rails".
RailSet build_rails(const TileCatalog& cat, const std::string& recipe_id, const Json& overrides, uint64_t seed, int px);
std::string check_rails_edges(const RailSet& r);
Image autoset_sheet(const AutoSet& a, int scale);

}  // namespace pm
