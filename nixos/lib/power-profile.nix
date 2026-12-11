{ lib }:
{
  type = lib.types.enum [
    "normal"
    "low-power"
    "performance"
  ];
}
