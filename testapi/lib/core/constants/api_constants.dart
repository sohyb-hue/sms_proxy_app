class ApiConstants {
  ApiConstants._();

  // Base URL for the live ASP.NET Core Web API
  static const String baseUrl = 'http://testapi13.runasp.net';

  // ASP.NET Core Identity Authentication Endpoints
  static const String register = '/register';
  static const String login = '/login';
  static const String refresh = '/refresh';
  static const String manageInfo = '/manage/info';

  // Categories CRUD Endpoints
  static const String categories = '/api/Categories';
}
