// Signs a real app folder with the bundled Zsign code and checks what is left inside.
// The signature is ad-hoc, so no certificate is needed. Usage: signing-checks <folder.app>
#include "common.h"
#include "bundle.h"
#include "macho.h"

static const char* const kProfile = "embedded.mobileprovision";
static const char* const kProfileData = "test profile";

static int failures = 0;

static void check(bool ok, const char* what)
{
	printf("%s %s\n", ok ? "ok  " : "FAIL", what);
	if (!ok) {
		failures++;
	}
}

static bool sign(const string& app, bool removeProfile)
{
	ZSignAsset asset;
	asset.m_bAdhoc = true;
	asset.m_strProvData = kProfileData;
	ZBundle bundle;
	return bundle.SignFolder(&asset, app, "uz.tezsign.check", "", "Check", {}, {}, true, false, false, removeProfile);
}

static string read(const string& app, const string& name)
{
	string data;
	ZFile::ReadFile((app + "/" + name).c_str(), data);
	return data;
}

static bool sealed(const string& app)
{
	jvalue resources;
	resources.read_plist(read(app, "_CodeSignature/CodeResources"));
	return resources["files"].has(kProfile) && resources["files2"].has(kProfile);
}

int main(int argc, char* argv[])
{
	if (argc != 2) {
		printf("usage: signing-checks <folder.app>\n");
		return 2;
	}
	ZLog::SetLogLever(ZLog::E_NONE);
	const string app = ZFile::GetFullPath(argv[1]);
	jvalue info;
	info.read_plist(read(app, "Info.plist"));
	const string binary = info["CFBundleExecutable"];

	check(sign(app, false), "signing succeeds");
	check(read(app, kProfile) == kProfileData, "the profile stays in the signed app");
	check(sealed(app), "the signature covers the profile");
	check(!read(app, "_CodeSignature/CodeResources").empty(), "the signature folder exists");
	ZMachO macho;
	check(!binary.empty() && macho.Init((app + "/" + binary).c_str()) && macho.CheckSignature(), "the main file is signed");
	macho.Free();

	check(sign(app, true), "signing without the profile succeeds");
	check(!ZFile::IsFileExists((app + "/" + kProfile).c_str()), "the profile is left out when asked");
	check(!sealed(app), "the signature does not name a missing profile");
	return failures == 0 ? 0 : 1;
}
