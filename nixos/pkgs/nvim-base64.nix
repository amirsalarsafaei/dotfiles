{
  vimUtils,
  fetchFromGitHub,
}:
vimUtils.buildVimPlugin {
  pname = "nvim-base64";
  version = "d5d2f3a";
  src = fetchFromGitHub {
    owner = "deponian";
    repo = "nvim-base64";
    rev = "d5d2f3a6787fb62f06a3f15db346ed84749b1c6b";
    hash = "sha256-zBhSQCxcFh5s1ekyoLy48IKB+nkj9JsUfz+KWSYGVYQ=";
  };
}
