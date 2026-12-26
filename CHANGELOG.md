# 6.30.223.271-29ubuntu1+z840.1 — 2026-12-26

* Keep Ubuntu 01–45 including the flexible-array correction. Import Debian
  46/47/48 in order for the source comparison; their new APIs are gated above 7.0.
* 49: process the four compiler-built objects with kbuild's objtool arguments
  before the vendor link on KLP_BUILD. Reject delayed IBT/LTO combinations.
* 50: brace RF-kill error paths and stop reading an undefined radio value after failed IO.
* 51: retain this workstation's explicit BSSID and optional channel join parameters.
* 52: hold an AP entry through connect and roam; refresh once if missing. Avoid
  dereferencing released IE storage and building roam information before the IE refresh.
* 53: preserve a pending join across an obsolete link-down; complete failed SET_SSID
  once, distinguish cancellation and forward deauthentication/disassociation reasons.
* 54: validate association IE sizes, check allocations and replace paired buffers together.
* 55: validate BSS record fields and construct a beacon/probe response independently
  of the last directed scan.
* 56: check firmware event indexes before handler lookup.
* Package the locally required MSI patch for the existing DKMS override. Use kbuild
  directly with the Ubuntu compiler name. Do not force roaming or power-management policies.
