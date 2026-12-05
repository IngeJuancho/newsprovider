/// Configuration for the serverless GitHub Actions ML recommendation backend.
class BackendConfig {
  BackendConfig._();

  static const String feedJsonUrl =
      'https://raw.githubusercontent.com/IngeJuancho/newsprovider/data/data/feed.json';

  static const String userProfileJsonUrl =
      'https://raw.githubusercontent.com/IngeJuancho/newsprovider/data/data/user_profile.json';
}
