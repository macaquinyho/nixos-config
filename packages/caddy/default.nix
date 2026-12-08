{ caddy }:
caddy.withPlugins {
  plugins = [
    "github.com/caddy-dns/desec@v1.1.0"
  ];
  hash = "sha256-Ha0Rmc9946Er9rT1qc0FxlglIjjYutDOras0LzKUf2M=";
}
