# TezSign · Premium Dark

iOS 17+ uchun tajriba loyihasi. Windows’da Swift sintaksisi tekshirildi. Xcode build va qurilmadagi sinov hali bajarilmadi.

## Mac’da yig‘ish

Xcode va Homebrew o‘rnatilgan Mac’da arxivni oching. Terminalda project.yml joylashgan papkaga o‘ting.

```sh
brew install xcodegen
xcodegen generate
xcodebuild -project TezSign.xcodeproj -scheme TezSign -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
open TezSign.xcodeproj
```

Xcode’da TezSign target → Signing & Capabilities orqali Team va noyob Bundle Identifier tanlang. iPhone’ni tanlab Run bosing. Birinchi yig‘ishda SwiftPM OpenSSL va ZIPFoundation yuklaydi. Ilovaning imzolash jarayoni server ishlatmaydi. Mahalliy ishlash uchun fayllarni On My iPhone’dan oling.

## Sinov

1. Sozlamalarda test P12, parol va mos mobileprovision saqlang. Ilovani qayta ochib nom qolganini tekshiring. Sertifikat holati va bekor qilinishi tekshirilmaydi.
2. Faqat o‘zingiz yaratgan, shifrlanmagan, bitta oddiy .app saqlagan IPA tanlang. Birinchi sinovda nom va ID maydonlarini bo‘sh qoldiring. Imzolashni bosing. Fayllar orqali IPA nusxasini saqlang. Noto‘g‘ri parol bilan yangi natija chiqmasligini tekshiring.
3. Qo‘shimcha funksiyalarda alohida sinovlar bajaring. O‘chiq parametrlar asl qiymatni saqlaydi. Game Mode qo‘llovi iOS qaroriga bog‘liq. Files faqat Documents uchun. Mos arm64 dylib ilova huquqlari bilan ishlaydi. Faqat o‘zingiz tekshirgan kutubxonani ishlating.
4. Mac’da natijani alohida papkada tekshiring.

```sh
unzip signed.ipa -d test-output
codesign --verify --deep --strict --verbose=2 test-output/Payload/*.app
plutil -p test-output/Payload/*.app/Info.plist
```

Fayl nomini signed.ipa ga almashtiring. Profil, qurilma va Bundle ID mos bo‘lishi kerak. Qurilmaga o‘rnatish alohida bajariladi. Kengaytmalar uchun alohida profillar, bir nechta dylib va bevosita Install hali yo‘q. Symlink bor yoki Payload hajmi 8 GiB dan katta arxiv rad etiladi.

## Manbalar

[Zsign-Package](https://github.com/khcrysalis/Zsign-Package/tree/c4ba9da4283031c07efa03bce42c4b8602d22e73) mahalliy nusxasi, MIT litsenziyasi Zsign/LICENSE ichida. [ZIPFoundation](https://github.com/weichsel/ZIPFoundation/tree/0.9.19) SwiftPM orqali ulanadi.
## IPA yig‘ish

Mac’da Xcode va XcodeGen o‘rnatilgach, loyiha papkasida `bash build.sh` buyrug‘ini bajaring. GitHub Actions uchun .github/workflows/ipa.yml ham mavjud. Asosiy papkada project.yml bo‘lishi lozim. Natija TezSign-unsigned.ipa bo‘ladi. Uni o‘rnatishdan oldin qurilmangizga mos profil va sertifikat bilan mahalliy imzolang. Sertifikatni repozitoriyga yuklamang.
