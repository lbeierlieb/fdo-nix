{
  buildGoModule,
  fetchFromGitHub,
}:
buildGoModule (finalAttrs: {
  pname = "go-fdo-server";
  version = "1.0.1";
  src = fetchFromGitHub {
    owner = "fido-device-onboard";
    repo = "go-fdo-server";
    rev = "v${finalAttrs.version}";
    hash = "sha256-69s7gvpxJ0FekQ3GrsrVoFK2h1VtkO0v7htN8RRHXhA=";
  };

  vendorHash = "sha256-tYmGnRFp1G8g1TUme/3vKbeOIr9vSzNjiFLPtKx5cxA=";

  meta.mainProgram = "go-fdo-server";
})
