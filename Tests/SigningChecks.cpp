// Signs a real app folder with the bundled Zsign code and checks what is left inside.
// Usage: signing-checks <folder.app> <identity folder made by make-identity.sh>
#include "common.h"
#include "bundle.h"
#include "macho.h"
#include "mach-o.h"
#include <openssl/cms.h>
#include <openssl/pem.h>
#include <openssl/err.h>

static const char* const kProfile = "embedded.mobileprovision";
static const char* const kProfileData = "test profile";
static const char* const kExtension = "PlugIns/Check.appex";
static const char* const kOldLibrary = "Frameworks/Old.dylib";
static const char* const kPlistHead = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<plist version=\"1.0\">\n";
static const uint32_t kArm64eOld = CPU_SUBTYPE_ARM64E;
static const uint32_t kArm64e = CPU_SUBTYPE_ARM64E | CPU_SUBTYPE_LIB64;

static int failures = 0;

static void check(bool ok, const char* what)
{
	printf("%s %s\n", ok ? "ok  " : "FAIL", what);
	if (!ok) {
		failures++;
	}
}

static string read(const string& app, const string& name)
{
	string data;
	ZFile::ReadFile((app + "/" + name).c_str(), data);
	return data;
}

static bool signWith(ZSignAsset& asset, const string& app, bool removeProfile)
{
	ZBundle bundle;
	return bundle.SignFolder(&asset, app, "uz.tezsign.check", "", "Check", {}, {}, true, false, false, removeProfile);
}

static bool sign(const string& app, bool removeProfile, const string& entitlements = "")
{
	ZSignAsset asset;
	asset.m_bAdhoc = true;
	asset.m_strProvData = kProfileData;
	asset.m_strEntitleData = entitlements;
	return signWith(asset, app, removeProfile);
}

static bool sealed(const string& app)
{
	jvalue resources;
	resources.read_plist(read(app, "_CodeSignature/CodeResources"));
	return resources["files"].has(kProfile) && resources["files2"].has(kProfile);
}

static uint32_t big(const string& data, size_t at)
{
	if (at + 4 > data.size()) {
		return 0;
	}
	const uint8_t* p = (const uint8_t*)data.data() + at;
	return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | p[3];
}

static uint32_t little(const string& data, size_t at)
{
	uint32_t value = 0;
	if (at + 4 <= data.size()) {
		memcpy(&value, data.data() + at, 4);
	}
	return value;
}

static void putBig(string& data, size_t at, uint32_t value)
{
	const char bytes[4] = { (char)(value >> 24), (char)(value >> 16), (char)(value >> 8), (char)value };
	data.replace(at, 4, bytes, 4);
}

// The parts of a code signature that iOS looks at before it starts a process.
struct Signature
{
	int directories = 0;
	int hashType = 0;
	uint64_t execFlags = 0;
	string directory;
	string der;
	string cms;
};

static Signature signature(const string& file)
{
	Signature found;
	size_t at = sizeof(mach_header_64);
	size_t base = 0;
	for (uint32_t i = 0; i < little(file, 16) && base == 0; i++) {
		if (LC_CODE_SIGNATURE == little(file, at)) {
			base = little(file, at + 8);
		}
		at += little(file, at + 4);
	}
	if (base == 0 || CSMAGIC_EMBEDDED_SIGNATURE != big(file, base)) {
		return found;
	}
	for (uint32_t i = 0; i < big(file, base + 8); i++) {
		const size_t start = base + big(file, base + 12 + i * 8 + 4);
		const string blob = file.substr(start, big(file, start + 4));
		switch (big(blob, 0)) {
		case CSMAGIC_CODEDIRECTORY:
			found.directories++;
			found.directory = blob;
			found.hashType = blob[37];
			found.execFlags = ((uint64_t)big(blob, 80) << 32) | big(blob, 84);
			break;
		case CSMAGIC_EMBEDDED_DER_ENTITLEMENTS:
			found.der = blob.substr(8);
			break;
		case CSMAGIC_BLOBWRAPPER:
			found.cms = blob.substr(8);
			break;
		}
	}
	return found;
}

static string entitlements(const string& debug)
{
	return string(kPlistHead) + "<dict><key>get-task-allow</key>" + debug +
		"<key>application-identifier</key><string>T.a</string></dict></plist>";
}

// What Apple's own codesign writes: [APPLICATION 16] { version 1, [CONTEXT 16] { sorted entries } }.
static string expectedDer(bool debug)
{
	const string first = string("\x30\x1d\x0c\x16") + "application-identifier" + string("\x0c\x03") + "T.a";
	const string second = string("\x30\x13\x0c\x0e") + "get-task-allow" + string("\x01\x01") + (debug ? '\xff' : '\0');
	const string entries = first + second;
	const string body = string("\x02\x01\x01\xb0") + (char)entries.size() + entries;
	return string("\x70") + (char)body.size() + body;
}

static void checkFormat(const string& app, const string& binary)
{
	check(sign(app, false, entitlements("<false/>")), "signing with release rights succeeds");
	const Signature release = signature(read(app, binary));
	check(release.directories == 1, "there is one list of hashes");
	check(release.hashType == 2, "the list uses SHA-256");
	check(release.execFlags == CS_EXECSEG_MAIN_BINARY, "a release app is not marked as a debug build");
	check(release.der == expectedDer(false), "the rights are written the way iOS reads them");

	check(sign(app, false, entitlements("<true/>")), "signing with debug rights succeeds");
	const Signature debug = signature(read(app, binary));
	check(debug.execFlags == (CS_EXECSEG_MAIN_BINARY | CS_EXECSEG_ALLOW_UNSIGNED), "a debug app is marked as one");
	check(debug.der == expectedDer(true), "the debug right is written as true");
}

static string fatFile(const string& slice, uint32_t inHeader, uint32_t inSlice)
{
	const uint32_t align = 16384;
	const uint32_t padded = ((uint32_t)slice.size() + align - 1) / align * align;
	string data(align, '\0');
	putBig(data, 0, FAT_MAGIC);
	putBig(data, 4, 2);
	for (uint32_t i = 0; i < 2; i++) {
		const size_t entry = 8 + i * 20;
		putBig(data, entry, CPU_TYPE_ARM64);
		putBig(data, entry + 4, i == 0 ? 0 : inHeader);
		putBig(data, entry + 8, align + i * padded);
		putBig(data, entry + 12, (uint32_t)slice.size());
		putBig(data, entry + 16, 14);
		string copy = slice;
		if (i == 1) {
			memcpy(&copy[8], &inSlice, 4);
		}
		copy.resize(padded, '\0');
		data += copy;
	}
	return data;
}

static void checkOldSlice(const string& app, const string& binary, uint32_t inHeader, uint32_t inSlice, const char* what)
{
	const string slice = read(app, binary);
	ZFile::CreateFolderV("%s/Frameworks", app.c_str());
	ZFile::WriteFile((app + "/" + kOldLibrary).c_str(), fatFile(slice, inHeader, inSlice));
	const bool done = sign(app, false);
	const string signedFile = read(app, kOldLibrary);
	const uint32_t header = big(signedFile, 32);
	const uint32_t inside = little(signedFile, big(signedFile, 36) + 8);
	check(done && header == kArm64e && inside == kArm64e, what);
	check(big(signedFile, 12) == 0 && little(signedFile, big(signedFile, 16) + 8) == little(slice, 8), "the ordinary slice is left alone");
	ZFile::RemoveFile((app + "/" + kOldLibrary).c_str());
}

// Same file as in the store: only the "encrypted" mark is set.
static void checkEncrypted(const string& app, const string& binary)
{
	string data = read(app, binary);
	size_t at = sizeof(mach_header_64);
	bool marked = false;
	for (uint32_t i = 0; i < little(data, 16); i++) {
		if (LC_ENCRYPTION_INFO_64 == little(data, at)) {
			data[at + 16] = 1;
			marked = true;
		}
		at += little(data, at + 4);
	}
	const string copy = app + "/Locked";
	ZFile::WriteFile(copy.c_str(), data);
	ZMachO open;
	check(open.Init((app + "/" + binary).c_str()) && !open.IsEncrypted(), "an ordinary app is not called encrypted");
	open.Free();
	ZMachO locked;
	check(marked && locked.Init(copy.c_str()) && locked.IsEncrypted(), "a store copy is recognised as encrypted");
	locked.Free();
	ZFile::RemoveFile(copy.c_str());
}

// Apps carry files that only look like programs: they must not stop signing, a library that can't be signed must.
static void checkOddFiles(const string& app)
{
	const string folder = app + "/Odd";
	ZFile::CreateFolder(folder.c_str());
	auto header = [](uint32_t type) {
		mach_header_64 h = {};
		h.magic = MH_MAGIC_64;
		h.cputype = CPU_TYPE_ARM64;
		h.filetype = type;
		return string((const char*)&h, sizeof(h));
	};
	const string javaClass("\xca\xfe\xba\xbe\0\0\0\x34" "0123456789012345678901234567890123456789", 48);
	ZFile::WriteFile((folder + "/object.o").c_str(), header(MH_OBJECT));
	ZFile::WriteFile((folder + "/Some.class").c_str(), javaClass);
	ZFile::WriteFile((folder + "/empty").c_str(), string());
	check(sign(app, false, entitlements("<false/>")), "files that only look like programs do not stop signing");
	check(read(app, "Odd/object.o") == header(MH_OBJECT) && read(app, "Odd/Some.class") == javaClass, "such files stay as they were");
	ZFile::WriteFile((folder + "/broken.dylib").c_str(), header(MH_DYLIB));
	check(!sign(app, false, entitlements("<false/>")), "a library that can not be signed is reported as failed");
	ZFile::RemoveFolder(folder.c_str());
}

static bool trusted(const Signature& made, const string& identity)
{
	if (made.cms.empty()) {
		return false;
	}
	const string pem = read(identity, "root.pem");
	BIO* rootText = BIO_new_mem_buf(pem.data(), (int)pem.size());
	X509* root = PEM_read_bio_X509(rootText, NULL, NULL, NULL);
	X509_STORE* store = X509_STORE_new();
	BIO* der = BIO_new_mem_buf(made.cms.data(), (int)made.cms.size());
	CMS_ContentInfo* cms = d2i_CMS_bio(der, NULL);
	BIO* content = BIO_new_mem_buf(made.directory.data(), (int)made.directory.size());
	const bool ok = root && cms && X509_STORE_add_cert(store, root) &&
		1 == CMS_verify(cms, NULL, store, content, NULL, CMS_BINARY);
	if (!ok) {
		ERR_print_errors_fp(stdout);
	}
	BIO_free(content);
	CMS_ContentInfo_free(cms);
	BIO_free(der);
	X509_STORE_free(store);
	X509_free(root);
	BIO_free(rootText);
	return ok;
}

static void checkCertificate(const string& app, const string& binary, const string& identity)
{
	const string extension = app + "/" + kExtension;
	ZFile::CreateFolderV("%s/PlugIns", app.c_str());
	ZFile::CreateFolder(extension.c_str());
	ZFile::WriteFile((extension + "/Check").c_str(), read(app, binary));
	ZFile::WriteFile((extension + "/Info.plist").c_str(), string(kPlistHead) +
		"<dict><key>CFBundleIdentifier</key><string>uz.tezsign.check.part</string>"
		"<key>CFBundleExecutable</key><string>Check</string></dict></plist>");

	ZSignAsset broken;
	broken.m_strTeamId = "CHECKTEAM1";
	broken.m_strProvData = kProfileData;
	check(!signWith(broken, app, false), "signing without a working certificate is reported as failed");

	ZSignAsset asset;
	check(asset.Init("", identity + "/check.p12", identity + "/check.mobileprovision", "", "check",
		false, asset.m_bSHA256Only, false), "the test certificate opens");
	check(signWith(asset, app, false), "signing with a certificate succeeds");

	const Signature made = signature(read(app, binary));
	check(made.directories == 1 && made.hashType == 2, "a certificate signature has one SHA-256 list");
	check(made.execFlags == CS_EXECSEG_MAIN_BINARY, "the app is marked as a main program");
	check(trusted(made, identity), "the certificate signature matches the list");
	string full;
	string empty;
	ZSHA::SHA256(made.directory, full);
	ZSHA::SHA256(string(), empty);
	check(!made.cms.empty() && made.cms.find(full) != string::npos, "the certificate signature names the real list");
	check(!made.cms.empty() && made.cms.find(empty) == string::npos, "it does not name a list that is not there");

	const Signature part = signature(read(app, string(kExtension) + "/Check"));
	check(part.execFlags == CS_EXECSEG_MAIN_BINARY, "an extension is marked as a main program");
	check(part.directories == 1 && !part.cms.empty(), "an extension is signed with the certificate");
	ZFile::RemoveFolder((app + "/PlugIns").c_str());
}

int main(int argc, char* argv[])
{
	if (argc != 3) {
		printf("usage: signing-checks <folder.app> <identity folder>\n");
		return 2;
	}
	setvbuf(stdout, NULL, _IONBF, 0); // keep the lines before a crash
	ZLog::SetLogLever(ZLog::E_NONE);
	const string app = ZFile::GetFullPath(argv[1]);
	const string identity = ZFile::GetFullPath(argv[2]);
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

	checkFormat(app, binary);
	checkOldSlice(app, binary, kArm64eOld, kArm64eOld, "an old arm64e slice is renewed");
	checkOldSlice(app, binary, kArm64e, kArm64eOld, "a slice that disagrees with the file header is renewed");
	checkEncrypted(app, binary);
	checkOddFiles(app);
	checkCertificate(app, binary, identity);
	check(sign(app, false, entitlements("<false/>")), "the app is left with a signature that codesign can read");
	return failures == 0 ? 0 : 1;
}
