{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:
buildGoModule rec {
  pname = "mcp-victoriametrics";
  version = "1.20.0";

  src = fetchFromGitHub {
    owner = "VictoriaMetrics-Community";
    repo = "mcp-victoriametrics";
    tag = "v${version}";
    hash = "sha256-b3D0t9159+fSfJ89EjkOuMO1qvvXz59GJGkqFpqntv4=";
  };

  vendorHash = null; # deps are vendored in-tree

  subPackages = [ "cmd/mcp-victoriametrics" ];

  ldflags = [
    "-s"
    "-w"
    "-X=main.version=${version}"
  ];

  meta = {
    description = "MCP server for VictoriaMetrics";
    homepage = "https://github.com/VictoriaMetrics-Community/mcp-victoriametrics";
    license = lib.licenses.asl20;
    mainProgram = "mcp-victoriametrics";
  };
}
