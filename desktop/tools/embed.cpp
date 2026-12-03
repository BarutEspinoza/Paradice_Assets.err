// © 2026 Byleem Codex.
// Herramienta de compilación: convierte archivos en un .cpp con matrices de bytes (interfaz incrustada en la app).
// Uso: px_embed salida.cpp archivo1 archivo2 ...   (el nombre incrustado es el nombre base del archivo)
#include <cstdio>
#include <string>
#include <vector>

int main(int argc, char** argv) {
  if (argc < 3) { std::fprintf(stderr, "uso: px_embed salida.cpp archivos...\n"); return 2; }
  std::FILE* out = std::fopen(argv[1], "wb");
  if (!out) { std::fprintf(stderr, "no se pudo escribir %s\n", argv[1]); return 1; }
  std::fprintf(out, "// Generado por px_embed; no editar.\n#include \"ui_data.hpp\"\nnamespace studio {\n");
  std::vector<std::string> names;
  std::vector<size_t> sizes;
  for (int i = 2; i < argc; i++) {
    std::FILE* in = std::fopen(argv[i], "rb");
    if (!in) { std::fprintf(stderr, "no se pudo leer %s\n", argv[i]); return 1; }
    std::string p = argv[i];
    size_t s = p.find_last_of("/\\");
    names.push_back(s == std::string::npos ? p : p.substr(s + 1));
    std::fprintf(out, "static const unsigned char f%d[] = {", i - 2);
    size_t n = 0;
    int c;
    unsigned char buf[4096];
    size_t got;
    while ((got = std::fread(buf, 1, sizeof buf, in)) > 0) {
      for (size_t k = 0; k < got; k++, n++) {
        if (n % 24 == 0) std::fprintf(out, "\n");
        std::fprintf(out, "%u,", (unsigned)buf[k]);
      }
    }
    (void)c;
    std::fprintf(out, "0};\n");
    sizes.push_back(n);
    std::fclose(in);
  }
  std::fprintf(out, "const EmbeddedFile kEmbedded[] = {\n");
  for (size_t i = 0; i < names.size(); i++) std::fprintf(out, "  {\"%s\", f%zu, %zu},\n", names[i].c_str(), i, sizes[i]);
  std::fprintf(out, "};\nconst size_t kEmbeddedCount = %zu;\n}  // namespace studio\n", names.size());
  std::fclose(out);
  return 0;
}
