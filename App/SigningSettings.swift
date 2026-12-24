import SwiftUI

struct SettingText: View {
    let title:String
    let note:String
    var body: some View {
        VStack(alignment:.leading,spacing:3) {
            Text(title)
            Text(note).font(.footnote).foregroundStyle(.secondary)
        }.fixedSize(horizontal:false,vertical:true).padding(.vertical,3)
    }
}

struct ExportSection: View {
    @Binding var config:ProjectSettings
    private var sizeNote:String {
        switch config.level {
        case 1: return "Rasm va videolardan boshqa hammasi siqiladi."
        case 2: return "Hammasi siqiladi. Fayl eng kichik chiqadi, lekin ko‘proq kutiladi."
        default: return "Siqilmaydi. Tez tayyor bo‘ladi, lekin fayl katta chiqadi."
        }
    }
    var body: some View {
        Section {
            Picker("Fayl turi",selection:$config.format) {
                Text("Asl holicha").tag(0)
                Text("IPA").tag(1)
                Text("TIPA").tag(2)
            }
            Picker("Fayl hajmi",selection:$config.level) {
                Text("Katta, tez").tag(0)
                Text("O‘rtacha").tag(1)
                Text("Kichik, sekin").tag(2)
            }
        } header: { Text("Tayyor fayl") } footer: {
            Text(sizeNote + " TIPA faqat TrollStore uchun kerak.")
        }.pickerStyle(.menu)
    }
}

struct ConfigPanel: View {
    @Binding var config:ProjectSettings
    var defaults = false

    private func row(_ title:String,_ note:String,_ icon:String,_ on:Binding<Bool>) -> some View {
        Toggle(isOn:on) {
            HStack(spacing:12) {
                GlyphTile(icon:icon)
                SettingText(title:title,note:note)
            }
        }
    }

    var body: some View {
        Form {
            if defaults { ExportSection(config:$config) }
            Section("Imzolangandan keyin") {
                row("O‘rnatish oynasini darhol ochish","Imzo tugashi bilan o‘rnatish oynasi chiqadi.","arrow.down.circle",$config.showInstall)
                row("Fayl nomiga «-signed» qo‘shish","Imzolangan faylni asl nusxadan ajratish oson bo‘ladi.","tag",$config.suffix)
            }
            Section("Ilovaga qo‘shiladi") {
                row("Hujjatlarini Files’da ko‘rsatish","Ilova saqlagan fayllar iPhone’ning Files ilovasida ko‘rinadi.","folder",$config.files)
                row("Boshqa ilovalardan fayl qabul qilish","Fayl ulashilganda bu ilova ham ro‘yxatda chiqadi. Faylni ocha olishi ilovaning o‘ziga bog‘liq.","square.and.arrow.down",$config.documentImport)
                row("O‘yin rejimi","O‘yin ochilganda iPhone unga ko‘proq quvvat beradi. Faqat o‘yinlar uchun, iOS 18 dan boshlab.","gamecontroller",$config.game)
            }
            Section("Ilovadan olib tashlanadi") {
                row("Ilova havolalari","Ikkinchi nusxa asl ilovaning havolalarini ochib yubormaydi. Brauzer orqali kirish ishlamay qolishi mumkin.","link",$config.removeURLs)
                row("Apple Watch qismi","Soat uchun ilova o‘chiriladi, fayl kichrayadi.","applewatch",$config.removeWatch)
            }
            Section("Logo") {
                row("Oq bo‘lib qolgan logoni tuzatish","Bosh ekranda logo o‘rniga oq kvadrat chiqsa, yoqing.","sun.max",$config.repairIcon)
                row("Eski logo belgisini olib tashlash","Faqat juda eski ilovalar uchun. Yangi iPhone’larda farqi sezilmaydi.","moon",$config.autoIcon)
            }
            Section {
                HStack {
                    Text("Eng past iOS versiyasi")
                    TextField("Asl holicha",text:$config.minimum).multilineTextAlignment(.trailing)
                        .keyboardType(.numbersAndPunctuation).autocorrectionDisabled()
                        .accessibilityLabel("Eng past iOS versiyasi")
                }
                if !config.minimum.isEmpty { Button("Asl holiga qaytarish") { config.minimum = "" } }
            } header: { Text("iOS versiyasi") } footer: {
                Text("Masalan, 16.0. Ilova eski iPhone’ga ham o‘rnatiladi, lekin u yerda ishlashi kafolatlanmaydi.")
            }
            if !defaults {
                Section {
                    Button("Umumiy sozlamalarga qaytarish") { config = .defaults }
                } footer: { Text("Sozlamalar → Imzolash sozlamalari’dagi tanlovlar qo‘yiladi.") }
            }
        }.blackCanvas().scrollDismissesKeyboard(.interactively)
    }
}

struct ProjectConfig: View {
    @Binding var config:ProjectSettings
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ConfigPanel(config:$config)
                .navigationTitle("Qo‘shimcha sozlamalar").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Tayyor") { dismiss() } }
        }
    }
}

struct DefaultConfig: View {
    @State private var prefs = ProjectSettings.defaults
    var body: some View {
        ConfigPanel(config:$prefs,defaults:true)
            .navigationTitle("Imzolash sozlamalari").navigationBarTitleDisplayMode(.inline)
            .onChange(of:prefs) {
                if let data = try? JSONEncoder().encode(prefs) { UserDefaults.standard.set(data,forKey:"defaultConfig17") }
            }
    }
}
