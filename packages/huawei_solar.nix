{
  lib,
  buildHomeAssistantComponent,
  fetchFromGitHub,
  huawei-solar,
}:

buildHomeAssistantComponent rec {
  owner = "wlcrs";
  domain = "huawei_solar";
  version = "2.3.4";

  src = fetchFromGitHub {
    owner = "wlcrs";
    repo = "huawei_solar";
    rev = version;
    hash = "sha256-O3XhiKGWiC6MDxF+J7HXzc8yulKKASl01a6FPo42MwU=";
  };

  dependencies = [ huawei-solar ];

  meta = with lib; {
    description = "Home Assistant integration for Huawei Solar inverters via Modbus";
    homepage = "https://github.com/wlcrs/huawei_solar";
    changelog = "https://github.com/wlcrs/huawei_solar/releases/tag/${version}";
    maintainers = with maintainers; [ Toomoch ];
    license = licenses.agpl3Only;
  };
}
