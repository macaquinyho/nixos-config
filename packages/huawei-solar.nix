{
  buildPythonPackage,
  fetchFromGitHub,
  lib,
  hatchling,
  hatch-vcs,
  tmodbus,
  pytest-asyncio,
  pytestCheckHook,
}:

buildPythonPackage rec {
  pname = "huawei-solar";
  version = "3.2.4";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "wlcrs";
    repo = "huawei-solar-lib";
    tag = "v${version}";
    hash = "sha256-RwKu80HoejK/oQILH/ykceqkQ9LYUI9dWlVSVj1lo60=";
  };

  build-system = [
    hatchling
    hatch-vcs
  ];

  dependencies = [
    tmodbus
  ]
  ++ tmodbus.optional-dependencies.async-serial;

  nativeCheckInputs = [
    pytest-asyncio
    pytestCheckHook
  ];

  # needs the host timezone, the build sandbox has none
  disabledTests = [ "test_emma_adopts_matching_host_timezone_across_dst" ];

  pythonImportsCheck = [ "huawei_solar" ];

  meta = with lib; {
    description = "Python library for connecting to Huawei SUN2000 Inverters over Modbus";
    homepage = "https://github.com/wlcrs/huawei-solar-lib";
    changelog = "https://github.com/wlcrs/huawei-solar-lib/releases/tag/v${version}";
    maintainers = with maintainers; [ Toomoch ];
    license = licenses.agpl3Only;
  };
}
