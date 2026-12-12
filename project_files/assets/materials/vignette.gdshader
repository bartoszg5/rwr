shader_type spatial;
// Maska rysowana bez oświetlenia, zawsze na wierzchu (bez testu głębi),
// z obu stron i bez rzucania cieni.
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;

// Siła winietowania: 0 = brak, 1 = maksymalne zawężenie pola widzenia.
// Ustawiana ze skryptu locomotion.gd na podstawie wychylenia lewego drążka.
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
// Promień przezroczystego środka przy minimalnym i maksymalnym winietowaniu
// (1.0 = krawędź ekranu w poziomie/pionie).
uniform float radius_open = 1.0;
uniform float radius_closed = 0.6;
// Szerokość miękkiego przejścia między środkiem a czarną krawędzią.
uniform float softness = 0.4;

void vertex() {
  // QuadMesh 1x1 ma wierzchołki od -0.5 do 0.5. Mnożąc przez 2, rozciągamy go
  // na cały ekran (przestrzeń przycięcia -1..1). Działa osobno dla każdego oka w VR.
  POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
  // Odległość piksela od środka ekranu (0 = środek, 1 = krawędź).
  vec2 p = UV * 2.0 - 1.0;
  float d = length(p);
  // Im większa intensywność, tym mniejsze przezroczyste "okno" w środku.
  float radius = mix(radius_open, radius_closed, intensity);
  float mask = smoothstep(radius, radius + softness, d);
  ALBEDO = vec3(0.0);
  // Przy intensywności 0 maska jest całkowicie niewidoczna.
  ALPHA = mask * smoothstep(0.0, 0.15, intensity);
}