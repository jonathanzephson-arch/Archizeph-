# Obtenir l'application sur votre téléphone

## Android, sans rien installer (depuis un ordinateur)
1. Créez un compte gratuit sur github.com.
2. Créez un dépôt (« New repository »), de préférence privé.
3. Décompressez archizeph.zip. Sur la page du dépôt, choisissez « uploading an existing file » et glissez-y TOUT le contenu du dossier archizeph.
4. Le dossier .github doit être envoyé aussi. S'il est invisible (Mac), affichez les fichiers cachés avec Cmd + Maj + point.
5. Ouvrez l'onglet « Actions » et attendez la fin de « Compiler ARCHIZEPH ».
6. Coche verte : téléchargez « archizeph-apk » en bas de la page, décompressez, copiez le fichier .apk sur le téléphone et ouvrez-le (autorisez l'installation).
7. Croix rouge : ouvrez l'étape en erreur, copiez le message et envoyez-le à Claude.

Cet APK sert aux essais. La publication sur le Play Store demandera une signature propre et un compte développeur.
Une nouvelle compilation peut avoir une autre signature : désinstaller l'ancienne version efface alors les projets.

## iOS
Il faut un Mac avec Xcode (ou un service de compilation macOS) et, pour distribuer, un compte Apple Developer payant.
    flutter create --platforms=ios --org com.archizeph --project-name archizeph .
    flutter pub get
    flutter build ios

## Pour un développeur
    flutter create --platforms=android,ios,windows --org com.archizeph --project-name archizeph .
    rm test/widget_test.dart
    flutter pub get && flutter analyze && flutter test && flutter run
