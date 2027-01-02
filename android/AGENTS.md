# AGENTS.md — Android (Build e Release)

Configurações específicas do projeto Android para o app Caderninho Digital.

---

## Estrutura

```
android/
├── app/
│   ├── build.gradle.kts          # Configuração do build (assinatura, SDK, targetSdk)
│   ├── google-services.json      # Firebase Android (não commitar, já está no .gitignore)
│   ├── release-keystore.jks      # Keystore de release (não commitar)
│   ├── key.properties            # Senhas do keystore (não commitar)
│   └── src/
│       └── main/
│           ├── AndroidManifest.xml  # Permissões, deep link, queries (WhatsApp)
│           └── ...
├── build.gradle.kts              # Build raiz (plugins, repositórios)
├── gradle.properties             # Propriedades do Gradle
├── settings.gradle.kts           # Módulos incluídos
└── local.properties              # SDK local (não commitar)
```

---

## build.gradle.kts (app) — Pontos críticos

1. **Assinatura de release:** lê `android/key.properties` via `rootProject.file("key.properties")`. Usa `signingConfigs.create("release")` em vez da debug key.
2. **targetSdk:** `targetSdk = maxOf(flutter.targetSdkVersion, 34)` — requisito obrigatório da Play Store desde agosto de 2024.
3. **minSdk:** `maxOf(flutter.minSdkVersion, 23)` — exigido pelo `firebase_core 4.x`.
4. **Plugins:** `com.android.application`, `com.google.gms.google-services`, `com.google.firebase.crashlytics`, `kotlin-android`, `dev.flutter.flutter-gradle-plugin`.

---

## AndroidManifest.xml

- Permissão `INTERNET`.
- Deep link para reset de senha do Supabase: `android:scheme="creditolocal"`.
- Queries para WhatsApp (`com.whatsapp`, `com.whatsapp.w4b`), `geo`, `https`, `http`.
- `android:exported="true"` na MainActivity.
- `android:label="Caderninho Digital"`.

---

## Como buildar release

```bash
# 1. Gerar keystore (já feito uma vez)
keytool -genkeypair -v -keystore android/app/release-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload \
  -storepass SUA_SENHA -keypass SUA_SENHA

# 2. Criar android/key.properties (ignorado pelo git)
storePassword=SUA_SENHA
keyPassword=SUA_SENHA
keyAlias=upload
storeFile=release-keystore.jks

# 3. Build do AAB para Play Store (injetar credenciais sensíveis via --dart-define)
flutter build appbundle --release \
  --dart-define=SUPABASE_URL=https://... \
  --dart-define=SUPABASE_ANON_KEY=... \
  --dart-define=SITE_VENDAS=https://fiado.asatechbr.com.br \
  --dart-define=WHATSAPP_VENDAS=55SEUNUMERO

# Artefato: build/app/outputs/bundle/release/app-release.aab
```

---

## Regras

- `key.properties`, `release-keystore.jks`, `google-services.json`, `local.properties` estão no `.gitignore` — **nunca commitar**.
- O `build.gradle.kts` é Kotlin DSL (`.kts`), não Groovy — usar `val`, não `def`; imports explícitos no topo se necessário.
- Não modificar `namespace` (`com.creditolocal.credito_local`) sem atualizar o Play Console correspondente.
