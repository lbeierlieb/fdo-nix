{
  buildGoModule,
  fetchFromGitHub,
}:
buildGoModule (finalAttrs: {
  pname = "go-fdo-client";
  version = "1.0.0";
  src = fetchFromGitHub {
    owner = "fido-device-onboard";
    repo = "go-fdo-client";
    rev = "v${finalAttrs.version}";
    hash = "sha256-nPSaL+s/XIGtx3eWRnmUxQFWKFYW+H6XIoVSz18iRzI=";
  };

  vendorHash = "sha256-9TnzTjEBU8C3tO8/OSxfkwwUL17q5CMhSE8F5J97jbg=";

  meta.mainProgram = "go-fdo-client";
})
