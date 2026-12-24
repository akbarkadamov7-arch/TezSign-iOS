<img src="App/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="96" alt="TezSign logosi">

# TezSign

iPhone’ning o‘zida IPA fayllarni imzolaydigan va o‘rnatadigan ilova. iOS 17 va undan yangi versiyalar uchun.

**[Yuklab olish](../../releases/latest)**

## Nimalar qiladi

- IPA va TIPA fayllarni import qiladi yoki HTTPS havoladan yuklaydi.
- O‘zingizning P12 sertifikatingiz va profilingiz bilan imzolaydi.
- Ilova nomi, logosi va Bundle ID’sini o‘zgartiradi. Shu yo‘l bilan ikkinchi nusxa o‘rnatsa bo‘ladi.
- Dylib qo‘shadi.
- Imzolangan ilovani shu iPhone’ga o‘rnatadi.

## O‘rnatish

1. [Yuklab olish sahifasidan](../../releases/latest) `.ipa` faylni oling. U imzolanmagan.
2. Uni qurilmangizga mos sertifikat va profil bilan imzolab o‘rnating. Profil `uz.tezstore.tezsign` ID’siga ruxsat berishi kerak.
3. TezSign ichida Sozlamalar → Sertifikat sahifasida P12 va profilingizni qo‘shing.

Faqat o‘zingizga tegishli yoki foydalanishga ruxsat berilgan ilovalarni imzolang.

## Maxfiylik

- IPA qurilmada imzolanadi. P12, parol va profil iPhone Keychain’ida saqlanadi.
- «O‘rnatish» bosilganda `api.palera.in` saytiga Bundle ID, versiya, mahalliy port va vaqtinchalik fayl yo‘li yuboriladi. Xizmat IP manzilingizni ham ko‘radi. IPA va P12 yuborilmaydi.

## Mac’da yig‘ish

Xcode 26 va Homebrew kerak.

```sh
brew install xcodegen
bash build.sh
```

Natija: `TezSign-unsigned.ipa`. Sertifikat, profil va parollarni repozitoriyga yuklamang.

## Manbalar

- [Zsign-Package](https://github.com/khcrysalis/Zsign-Package/tree/c4ba9da4283031c07efa03bce42c4b8602d22e73) asosidagi o‘zgartirilgan nusxa. MIT litsenziyasi: [Zsign/LICENSE](Zsign/LICENSE).
- [ZIPFoundation](https://github.com/weichsel/ZIPFoundation/tree/0.9.19), MIT.
