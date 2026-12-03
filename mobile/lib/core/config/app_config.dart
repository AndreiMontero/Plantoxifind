/// Centralized configuration for PlanToxiFind mobile app.
/// Environment values are injected at build time via `--dart-define` or `--dart-define-from-file=env.json`.

class AppConfig {
  AppConfig._(); // prevent instantiation

  /// Backend API Gateway base URL (no trailing slash)
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://your-api-id.execute-api.your-region.amazonaws.com/Prod',
  );

  /// AWS Cognito User Pool ID
  static const String cognitoUserPoolId = String.fromEnvironment(
    'COGNITO_USER_POOL_ID',
    defaultValue: 'your-region_YourPoolId',
  );

  /// AWS Cognito User Pool Client ID
  static const String cognitoClientId = String.fromEnvironment(
    'COGNITO_CLIENT_ID',
    defaultValue: 'your-cognito-app-client-id',
  );

  static bool get isConfigured =>
      !apiBaseUrl.contains('your-api-id') &&
      !cognitoUserPoolId.contains('YourPoolId') &&
      !cognitoClientId.contains('your-cognito-app-client-id');
}
