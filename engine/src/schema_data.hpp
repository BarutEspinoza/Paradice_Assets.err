// © 2026 Byleem Codex.
// GENERADO por `python -m generator.tools.gen_schema_header`. No editar a mano.
// Esquemas de parámetros de los arquetipos (JSON canónico), idénticos a `python -m generator schema <arq>`.
#pragma once

namespace pm {
struct SchemaText { const char* name; const char* json; };
static const SchemaText kSchemaTexts[] = {
    {"cat", R"JSON([
 {
  "id": "size",
  "label_es": "Tamaño",
  "type": "float",
  "min": 0.7,
  "max": 1.4,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "fat",
  "label_es": "Gordura",
  "type": "float",
  "min": 0.7,
  "max": 1.5,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "body_len",
  "label_es": "Largo del cuerpo",
  "type": "float",
  "min": 0.75,
  "max": 1.35,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "leg_len",
  "label_es": "Largo de patas",
  "type": "float",
  "min": 0.6,
  "max": 1.5,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "coat",
  "label_es": "Pelaje",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "fur_orange",
  "options": [
   {
    "id": "fur_brown",
    "label_es": "Marrón"
   },
   {
    "id": "fur_black",
    "label_es": "Negro"
   },
   {
    "id": "fur_grey",
    "label_es": "Gris"
   },
   {
    "id": "fur_cream",
    "label_es": "Crema"
   },
   {
    "id": "fur_orange",
    "label_es": "Naranja"
   },
   {
    "id": "fur_white",
    "label_es": "Blanco"
   }
  ],
  "group": "color"
 },
 {
  "id": "head",
  "label_es": "Tamaño de cabeza",
  "type": "float",
  "min": 0.8,
  "max": 1.3,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cabeza"
 },
 {
  "id": "snout_len",
  "label_es": "Largo del hocico",
  "type": "float",
  "min": 0.5,
  "max": 1.8,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cabeza"
 },
 {
  "id": "ear_size",
  "label_es": "Tamaño de orejas",
  "type": "float",
  "min": 0.5,
  "max": 1.6,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cabeza"
 },
 {
  "id": "ears",
  "label_es": "Tipo de orejas",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "pointed",
  "options": [
   {
    "id": "pointed",
    "label_es": "Puntiagudas"
   },
   {
    "id": "floppy",
    "label_es": "Caídas"
   },
   {
    "id": "small",
    "label_es": "Pequeñas"
   }
  ],
  "group": "cabeza"
 },
 {
  "id": "ear_color",
  "label_es": "Color de orejas",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "coat",
  "options": [
   {
    "id": "coat",
    "label_es": "Igual que el pelaje"
   },
   {
    "id": "fur_brown",
    "label_es": "Marrón"
   },
   {
    "id": "fur_black",
    "label_es": "Negro"
   },
   {
    "id": "fur_grey",
    "label_es": "Gris"
   },
   {
    "id": "fur_cream",
    "label_es": "Crema"
   },
   {
    "id": "fur_orange",
    "label_es": "Naranja"
   },
   {
    "id": "fur_white",
    "label_es": "Blanco"
   }
  ],
  "group": "color"
 },
 {
  "id": "tail_len",
  "label_es": "Largo de cola",
  "type": "float",
  "min": 0.3,
  "max": 2.0,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cola"
 }
])JSON"},
    {"chair", R"JSON([
 {
  "id": "wood",
  "label_es": "Madera",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "wood",
  "options": [
   {
    "id": "wood",
    "label_es": "Madera"
   },
   {
    "id": "wood_light",
    "label_es": "Madera clara"
   },
   {
    "id": "bark",
    "label_es": "Corteza"
   }
  ],
  "group": "material"
 },
 {
  "id": "cushion",
  "label_es": "Cojín",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "cushion",
  "options": [
   {
    "id": "cloth_red",
    "label_es": "Rojo"
   },
   {
    "id": "cloth_blue",
    "label_es": "Azul"
   },
   {
    "id": "cloth_green",
    "label_es": "Verde"
   },
   {
    "id": "cloth_ochre",
    "label_es": "Ocre"
   },
   {
    "id": "cloth_purple",
    "label_es": "Morado"
   },
   {
    "id": "cloth_teal",
    "label_es": "Turquesa"
   },
   {
    "id": "cloth_linen",
    "label_es": "Lino"
   },
   {
    "id": "cushion",
    "label_es": "Granate"
   }
  ],
  "group": "material"
 },
 {
  "id": "width",
  "label_es": "Ancho",
  "type": "float",
  "min": 0.7,
  "max": 1.4,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "forma"
 },
 {
  "id": "back",
  "label_es": "Alto del respaldo",
  "type": "float",
  "min": 0.6,
  "max": 1.6,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "forma"
 }
])JSON"},
    {"cow", R"JSON([
 {
  "id": "kind",
  "label_es": "Tipo",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "cow",
  "options": [
   {
    "id": "cow",
    "label_es": "Vaca"
   },
   {
    "id": "ox",
    "label_es": "Buey"
   },
   {
    "id": "bull",
    "label_es": "Toro"
   }
  ],
  "group": "cuerpo"
 },
 {
  "id": "breed",
  "label_es": "Raza",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "holstein",
  "options": [
   {
    "id": "holstein",
    "label_es": "Holstein (blanca y negra)"
   },
   {
    "id": "jersey",
    "label_es": "Jersey (canela)"
   },
   {
    "id": "hereford",
    "label_es": "Hereford (roja, cara blanca)"
   },
   {
    "id": "angus",
    "label_es": "Angus (negra)"
   },
   {
    "id": "brown",
    "label_es": "Parda"
   }
  ],
  "group": "color"
 },
 {
  "id": "size",
  "label_es": "Tamaño",
  "type": "float",
  "min": 0.85,
  "max": 1.15,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "fat",
  "label_es": "Gordura",
  "type": "float",
  "min": 0.8,
  "max": 1.25,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "horns",
  "label_es": "Cuernos",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "auto",
  "options": [
   {
    "id": "auto",
    "label_es": "Según raza"
   },
   {
    "id": "none",
    "label_es": "Sin cuernos"
   },
   {
    "id": "short",
    "label_es": "Cortos"
   },
   {
    "id": "long",
    "label_es": "Largos"
   }
  ],
  "group": "cabeza"
 },
 {
  "id": "pattern",
  "label_es": "Dibujo de manchas",
  "type": "int",
  "min": 0,
  "max": 999,
  "step": 1,
  "default": 7,
  "options": [],
  "group": "color"
 },
 {
  "id": "yoke",
  "label_es": "Yugo y arreos",
  "type": "bool",
  "min": null,
  "max": null,
  "step": null,
  "default": false,
  "options": [],
  "group": "equipo"
 }
])JSON"},
    {"dog", R"JSON([
 {
  "id": "size",
  "label_es": "Tamaño",
  "type": "float",
  "min": 0.7,
  "max": 1.4,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "fat",
  "label_es": "Gordura",
  "type": "float",
  "min": 0.7,
  "max": 1.5,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "body_len",
  "label_es": "Largo del cuerpo",
  "type": "float",
  "min": 0.75,
  "max": 1.35,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "leg_len",
  "label_es": "Largo de patas",
  "type": "float",
  "min": 0.6,
  "max": 1.5,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "coat",
  "label_es": "Pelaje",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "fur_brown",
  "options": [
   {
    "id": "fur_brown",
    "label_es": "Marrón"
   },
   {
    "id": "fur_black",
    "label_es": "Negro"
   },
   {
    "id": "fur_grey",
    "label_es": "Gris"
   },
   {
    "id": "fur_cream",
    "label_es": "Crema"
   },
   {
    "id": "fur_orange",
    "label_es": "Naranja"
   },
   {
    "id": "fur_white",
    "label_es": "Blanco"
   }
  ],
  "group": "color"
 },
 {
  "id": "head",
  "label_es": "Tamaño de cabeza",
  "type": "float",
  "min": 0.8,
  "max": 1.3,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cabeza"
 },
 {
  "id": "snout_len",
  "label_es": "Largo del hocico",
  "type": "float",
  "min": 0.5,
  "max": 1.8,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cabeza"
 },
 {
  "id": "ear_size",
  "label_es": "Tamaño de orejas",
  "type": "float",
  "min": 0.5,
  "max": 1.6,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cabeza"
 },
 {
  "id": "ears",
  "label_es": "Tipo de orejas",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "floppy",
  "options": [
   {
    "id": "pointed",
    "label_es": "Puntiagudas"
   },
   {
    "id": "floppy",
    "label_es": "Caídas"
   },
   {
    "id": "small",
    "label_es": "Pequeñas"
   }
  ],
  "group": "cabeza"
 },
 {
  "id": "ear_color",
  "label_es": "Color de orejas",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "fur_black",
  "options": [
   {
    "id": "coat",
    "label_es": "Igual que el pelaje"
   },
   {
    "id": "fur_brown",
    "label_es": "Marrón"
   },
   {
    "id": "fur_black",
    "label_es": "Negro"
   },
   {
    "id": "fur_grey",
    "label_es": "Gris"
   },
   {
    "id": "fur_cream",
    "label_es": "Crema"
   },
   {
    "id": "fur_orange",
    "label_es": "Naranja"
   },
   {
    "id": "fur_white",
    "label_es": "Blanco"
   }
  ],
  "group": "color"
 },
 {
  "id": "tail_len",
  "label_es": "Largo de cola",
  "type": "float",
  "min": 0.3,
  "max": 2.0,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cola"
 }
])JSON"},
    {"humanoid", R"JSON([
 {
  "id": "height",
  "label_es": "Altura",
  "type": "float",
  "min": 0.8,
  "max": 1.25,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "build",
  "label_es": "Complexión (delgado - grueso)",
  "type": "float",
  "min": 0.7,
  "max": 1.45,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "muscle",
  "label_es": "Musculatura",
  "type": "float",
  "min": 0.0,
  "max": 1.0,
  "step": 0.01,
  "default": 0.2,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "belly",
  "label_es": "Barriga",
  "type": "float",
  "min": 0.0,
  "max": 1.0,
  "step": 0.01,
  "default": 0.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "shoulders",
  "label_es": "Anchura de hombros",
  "type": "float",
  "min": 0.75,
  "max": 1.4,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "torso_len",
  "label_es": "Largo del torso",
  "type": "float",
  "min": 0.75,
  "max": 1.35,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "legs",
  "label_es": "Largo de piernas",
  "type": "float",
  "min": 0.7,
  "max": 1.4,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "arm_len",
  "label_es": "Largo de brazos",
  "type": "float",
  "min": 0.75,
  "max": 1.35,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "hand",
  "label_es": "Tamaño de manos",
  "type": "float",
  "min": 0.7,
  "max": 1.6,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "foot",
  "label_es": "Tamaño de pies",
  "type": "float",
  "min": 0.7,
  "max": 1.6,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "skin",
  "label_es": "Piel",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "skin_1",
  "options": [
   {
    "id": "skin_1",
    "label_es": "Beige"
   },
   {
    "id": "skin_2",
    "label_es": "Bronceada"
   },
   {
    "id": "skin_3",
    "label_es": "Oscura"
   },
   {
    "id": "skin_4",
    "label_es": "Pálida"
   }
  ],
  "group": "cuerpo"
 },
 {
  "id": "head",
  "label_es": "Tamaño de cabeza",
  "type": "float",
  "min": 0.8,
  "max": 1.4,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cabeza"
 },
 {
  "id": "neck",
  "label_es": "Cuello",
  "type": "float",
  "min": 0.0,
  "max": 1.0,
  "step": 0.01,
  "default": 0.25,
  "options": [],
  "group": "cabeza"
 },
 {
  "id": "hair_style",
  "label_es": "Peinado",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "short",
  "options": [
   {
    "id": "short",
    "label_es": "Corto"
   },
   {
    "id": "long",
    "label_es": "Largo"
   },
   {
    "id": "bald",
    "label_es": "Calvo"
   },
   {
    "id": "tuft",
    "label_es": "Mechón"
   }
  ],
  "group": "cabeza"
 },
 {
  "id": "hair",
  "label_es": "Color de pelo",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "hair_brown",
  "options": [
   {
    "id": "hair_black",
    "label_es": "Negro"
   },
   {
    "id": "hair_brown",
    "label_es": "Castaño"
   },
   {
    "id": "hair_blond",
    "label_es": "Rubio"
   },
   {
    "id": "hair_red",
    "label_es": "Pelirrojo"
   },
   {
    "id": "hair_grey",
    "label_es": "Canoso"
   }
  ],
  "group": "cabeza"
 },
 {
  "id": "beard",
  "label_es": "Barba",
  "type": "bool",
  "min": null,
  "max": null,
  "step": null,
  "default": false,
  "options": [],
  "group": "cabeza"
 },
 {
  "id": "shirt",
  "label_es": "Camisa",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "cloth_blue",
  "options": [
   {
    "id": "cloth_red",
    "label_es": "Rojo"
   },
   {
    "id": "cloth_blue",
    "label_es": "Azul"
   },
   {
    "id": "cloth_green",
    "label_es": "Verde"
   },
   {
    "id": "cloth_ochre",
    "label_es": "Ocre"
   },
   {
    "id": "cloth_purple",
    "label_es": "Morado"
   },
   {
    "id": "cloth_teal",
    "label_es": "Turquesa"
   },
   {
    "id": "cloth_linen",
    "label_es": "Lino"
   }
  ],
  "group": "ropa"
 },
 {
  "id": "pants",
  "label_es": "Pantalón",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "pants_brown",
  "options": [
   {
    "id": "pants_brown",
    "label_es": "Marrón"
   },
   {
    "id": "pants_blue",
    "label_es": "Azul"
   },
   {
    "id": "pants_grey",
    "label_es": "Gris"
   },
   {
    "id": "leather",
    "label_es": "Cuero"
   }
  ],
  "group": "ropa"
 },
 {
  "id": "shoes",
  "label_es": "Calzado",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "leather",
  "options": [
   {
    "id": "leather",
    "label_es": "Cuero"
   },
   {
    "id": "pants_grey",
    "label_es": "Gris"
   },
   {
    "id": "pants_blue",
    "label_es": "Azul"
   }
  ],
  "group": "ropa"
 },
 {
  "id": "hat",
  "label_es": "Sombrero",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "none",
  "options": [
   {
    "id": "none",
    "label_es": "Ninguno"
   },
   {
    "id": "cap",
    "label_es": "Gorra"
   },
   {
    "id": "straw",
    "label_es": "Paja"
   },
   {
    "id": "hood",
    "label_es": "Capucha"
   }
  ],
  "group": "ropa"
 },
 {
  "id": "hat_color",
  "label_es": "Color del sombrero",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "cloth_ochre",
  "options": [
   {
    "id": "cloth_red",
    "label_es": "Rojo"
   },
   {
    "id": "cloth_blue",
    "label_es": "Azul"
   },
   {
    "id": "cloth_green",
    "label_es": "Verde"
   },
   {
    "id": "cloth_ochre",
    "label_es": "Ocre"
   },
   {
    "id": "cloth_purple",
    "label_es": "Morado"
   },
   {
    "id": "cloth_teal",
    "label_es": "Turquesa"
   },
   {
    "id": "cloth_linen",
    "label_es": "Lino"
   }
  ],
  "group": "ropa"
 },
 {
  "id": "backpack",
  "label_es": "Mochila",
  "type": "bool",
  "min": null,
  "max": null,
  "step": null,
  "default": false,
  "options": [],
  "group": "accesorios"
 }
])JSON"},
    {"item", R"JSON([
 {
  "id": "kind",
  "label_es": "Objeto",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "sword",
  "options": [
   {
    "id": "sword",
    "label_es": "Espada"
   },
   {
    "id": "axe",
    "label_es": "Hacha"
   },
   {
    "id": "potion",
    "label_es": "Poción"
   },
   {
    "id": "chest",
    "label_es": "Cofre"
   },
   {
    "id": "coin",
    "label_es": "Moneda"
   },
   {
    "id": "shield",
    "label_es": "Escudo"
   },
   {
    "id": "bow",
    "label_es": "Arco"
   }
  ],
  "group": "forma"
 },
 {
  "id": "size",
  "label_es": "Tamaño",
  "type": "float",
  "min": 0.7,
  "max": 1.4,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "forma"
 },
 {
  "id": "length",
  "label_es": "Largo",
  "type": "float",
  "min": 0.7,
  "max": 1.4,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "forma"
 },
 {
  "id": "width",
  "label_es": "Ancho",
  "type": "float",
  "min": 0.7,
  "max": 1.4,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "forma"
 },
 {
  "id": "style",
  "label_es": "Estilo",
  "type": "int",
  "min": 0,
  "max": 2,
  "step": 1,
  "default": 0,
  "options": [],
  "group": "forma"
 },
 {
  "id": "metal",
  "label_es": "Metal",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "metal",
  "options": [
   {
    "id": "metal",
    "label_es": "Acero"
   },
   {
    "id": "iron",
    "label_es": "Hierro"
   },
   {
    "id": "bronze",
    "label_es": "Bronce"
   },
   {
    "id": "gold",
    "label_es": "Oro"
   }
  ],
  "group": "material"
 },
 {
  "id": "trim",
  "label_es": "Remates",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "gold",
  "options": [
   {
    "id": "gold",
    "label_es": "Oro"
   },
   {
    "id": "bronze",
    "label_es": "Bronce"
   },
   {
    "id": "metal",
    "label_es": "Acero"
   },
   {
    "id": "iron",
    "label_es": "Hierro"
   }
  ],
  "group": "material"
 },
 {
  "id": "wood",
  "label_es": "Madera",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "wood",
  "options": [
   {
    "id": "wood",
    "label_es": "Madera"
   },
   {
    "id": "wood_light",
    "label_es": "Madera clara"
   },
   {
    "id": "bark",
    "label_es": "Corteza"
   }
  ],
  "group": "material"
 },
 {
  "id": "accent",
  "label_es": "Color de acento",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "cloth_red",
  "options": [
   {
    "id": "cloth_red",
    "label_es": "Rojo"
   },
   {
    "id": "cloth_blue",
    "label_es": "Azul"
   },
   {
    "id": "cloth_green",
    "label_es": "Verde"
   },
   {
    "id": "cloth_ochre",
    "label_es": "Ocre"
   },
   {
    "id": "cloth_purple",
    "label_es": "Morado"
   },
   {
    "id": "cloth_teal",
    "label_es": "Turquesa"
   },
   {
    "id": "cloth_linen",
    "label_es": "Lino"
   }
  ],
  "group": "material"
 }
])JSON"},
    {"pig", R"JSON([
 {
  "id": "size",
  "label_es": "Tamaño",
  "type": "float",
  "min": 0.7,
  "max": 1.4,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "fat",
  "label_es": "Gordura",
  "type": "float",
  "min": 0.7,
  "max": 1.5,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "body_len",
  "label_es": "Largo del cuerpo",
  "type": "float",
  "min": 0.75,
  "max": 1.35,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "leg_len",
  "label_es": "Largo de patas",
  "type": "float",
  "min": 0.6,
  "max": 1.5,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cuerpo"
 },
 {
  "id": "coat",
  "label_es": "Piel",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "pig_pink",
  "options": [
   {
    "id": "pig_pink",
    "label_es": "Rosa"
   },
   {
    "id": "pig_pale",
    "label_es": "Rosa pálido"
   },
   {
    "id": "pig_dark",
    "label_es": "Oscuro"
   }
  ],
  "group": "color"
 },
 {
  "id": "head",
  "label_es": "Tamaño de cabeza",
  "type": "float",
  "min": 0.8,
  "max": 1.3,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cabeza"
 },
 {
  "id": "snout_len",
  "label_es": "Largo del hocico",
  "type": "float",
  "min": 0.5,
  "max": 1.8,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cabeza"
 },
 {
  "id": "ear_size",
  "label_es": "Tamaño de orejas",
  "type": "float",
  "min": 0.5,
  "max": 1.6,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cabeza"
 },
 {
  "id": "ears",
  "label_es": "Tipo de orejas",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "floppy",
  "options": [
   {
    "id": "pointed",
    "label_es": "Puntiagudas"
   },
   {
    "id": "floppy",
    "label_es": "Caídas"
   },
   {
    "id": "small",
    "label_es": "Pequeñas"
   }
  ],
  "group": "cabeza"
 },
 {
  "id": "ear_color",
  "label_es": "Color de orejas",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "coat",
  "options": [
   {
    "id": "coat",
    "label_es": "Igual que el pelaje"
   },
   {
    "id": "pig_pink",
    "label_es": "Rosa"
   },
   {
    "id": "pig_pale",
    "label_es": "Rosa pálido"
   },
   {
    "id": "pig_dark",
    "label_es": "Oscuro"
   }
  ],
  "group": "color"
 },
 {
  "id": "tail_len",
  "label_es": "Largo de cola",
  "type": "float",
  "min": 0.3,
  "max": 2.0,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "cola"
 }
])JSON"},
    {"tree", R"JSON([
 {
  "id": "height",
  "label_es": "Altura",
  "type": "float",
  "min": 0.6,
  "max": 1.6,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "tronco"
 },
 {
  "id": "trunk_width",
  "label_es": "Grosor del tronco",
  "type": "float",
  "min": 0.6,
  "max": 1.8,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "tronco"
 },
 {
  "id": "lean",
  "label_es": "Inclinación",
  "type": "float",
  "min": -1.0,
  "max": 1.0,
  "step": 0.01,
  "default": 0.0,
  "options": [],
  "group": "tronco"
 },
 {
  "id": "trunk",
  "label_es": "Corteza",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "bark",
  "options": [
   {
    "id": "bark",
    "label_es": "Corteza"
   },
   {
    "id": "wood",
    "label_es": "Madera"
   }
  ],
  "group": "tronco"
 },
 {
  "id": "canopy",
  "label_es": "Tamaño de la copa",
  "type": "float",
  "min": 0.6,
  "max": 1.6,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "copa"
 },
 {
  "id": "canopy_shape",
  "label_es": "Forma de la copa",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "round",
  "options": [
   {
    "id": "round",
    "label_es": "Redonda"
   },
   {
    "id": "oval",
    "label_es": "Ovalada"
   },
   {
    "id": "wide",
    "label_es": "Ancha"
   },
   {
    "id": "cone",
    "label_es": "Cónica"
   }
  ],
  "group": "copa"
 },
 {
  "id": "blobs",
  "label_es": "Volúmenes de la copa",
  "type": "int",
  "min": 3,
  "max": 5,
  "step": 1,
  "default": 4,
  "options": [],
  "group": "copa"
 },
 {
  "id": "leaves",
  "label_es": "Hoja principal",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "leaf_green",
  "options": [
   {
    "id": "leaf_green",
    "label_es": "Verde"
   },
   {
    "id": "leaf_dark",
    "label_es": "Verde oscuro"
   },
   {
    "id": "leaf_autumn",
    "label_es": "Otoño"
   }
  ],
  "group": "copa"
 },
 {
  "id": "leaves2",
  "label_es": "Hoja secundaria",
  "type": "enum",
  "min": null,
  "max": null,
  "step": null,
  "default": "leaf_dark",
  "options": [
   {
    "id": "leaf_green",
    "label_es": "Verde"
   },
   {
    "id": "leaf_dark",
    "label_es": "Verde oscuro"
   },
   {
    "id": "leaf_autumn",
    "label_es": "Otoño"
   }
  ],
  "group": "copa"
 },
 {
  "id": "wind",
  "label_es": "Viento",
  "type": "float",
  "min": 0.0,
  "max": 2.0,
  "step": 0.01,
  "default": 1.0,
  "options": [],
  "group": "animación"
 }
])JSON"},
};
}  // namespace pm
