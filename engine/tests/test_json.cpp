// © 2026 Byleem Codex.
#include <cmath>
#include <cstring>
#include "mathx.hpp"
#include "testutil.hpp"

using namespace pm;

int main() {
  // repr de float idéntico a Python
  CHECK(py_float_repr(40.0) == "40.0");
  CHECK(py_float_repr(0.1) == "0.1");
  CHECK(py_float_repr(26.2737) == "26.2737");
  CHECK(py_float_repr(1e-5) == "1e-05");
  CHECK(py_float_repr(0.0001) == "0.0001");
  CHECK(py_float_repr(1e16) == "1e+16");
  CHECK(py_float_repr(123456789012345.0) == "123456789012345.0");
  CHECK(py_float_repr(-2.5) == "-2.5");
  CHECK(py_float_repr(0.30000000000000004) == "0.30000000000000004");
  CHECK(py_float_repr(5e-324) == "5e-324");
  // round(x, nd) de Python (mitad a par sobre el valor binario exacto)
  CHECK(py_round_digits(2.675, 2) == 2.67);
  CHECK(py_round_digits(0.5, 0) == 0.0);
  CHECK(py_round_digits(1.0005, 3) == 1.0);
  // parseo
  Json j;
  std::string err;
  const char* txt = "{\"a\": [1, 2.0, -3e2, true, null, \"x\\u00f3\\n\"], \"b\": {}, \"a\": 9}";
  CHECK(Json::parse(txt, std::strlen(txt), j, err));
  CHECK(j.size() == 2);                       // clave duplicada: la última gana, posición de la primera
  CHECK(j.members()[0].first == "a");
  CHECK(j.get("a").is_int() && j.get("a").as_int() == 9);
  Json k;
  const char* t2 = "[1, 2.0, -3e2, true, null, \"x\\u00f3\\n\"]";
  CHECK(Json::parse(t2, std::strlen(t2), k, err));
  CHECK(k.at(0).is_int() && k.at(1).is_real() && k.at(2).is_real() && k.at(2).num() == -300.0);
  CHECK(k.at(5).str() == "x\xC3\xB3\n");
  CHECK(k.dump(1) == "[\n 1,\n 2.0,\n -300.0,\n true,\n null,\n \"x\xC3\xB3\\n\"\n]");
  // errores sin excepciones
  const char* bad[] = {"", "{", "[1,]", "{\"a\" 1}", "01", "1.", "\"abc", "[1] x", "{\"a\":nul}", "\"\\ud800\""};
  for (const char* b : bad) {
    Json x;
    std::string e;
    CHECK_MSG(!Json::parse(b, std::strlen(b), x, e), b);
  }
  // anidamiento excesivo: debe fallar limpiamente, no desbordar la pila
  std::string deep(5000, '[');
  Json d;
  std::string e2;
  CHECK(!Json::parse(deep.data(), deep.size(), d, e2));
  // enteros de 64 bits sin signo
  const char* big = "[18446744073709551615, -9223372036854775808]";
  Json b2;
  CHECK(Json::parse(big, std::strlen(big), b2, err));
  CHECK(b2.at(0).is_unsigned() && b2.at(0).as_uint() == 18446744073709551615ULL);
  CHECK(b2.dump() == "[18446744073709551615, -9223372036854775808]");
  return finish("test_json");
}
