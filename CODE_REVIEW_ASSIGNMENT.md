# Structured Code Review: Login Authentication

## Code selected for review

The feature selected for this review is the login authentication flow. The main code is in:

- `lib/services/auth_service.dart`
- `lib/models/user_role.dart`

These files should be uploaded with this review. The feature is small enough to explain clearly, but it is more than a single short function: it sends requests to the backend, validates responses, converts role data, creates a session, handles errors, and logs out an incorrectly matched account.

## 1. Trace the request or input through the code

The process begins when the login screen calls `ApiAuthService.signIn`. It supplies the username, password, and the role selected by the user as `expectedRole`.

Inside `signIn`, the username is cleaned with `username.trim()`. The username and password are then converted to JSON with `jsonEncode` and sent to `/api/login` in an HTTP POST request. The request includes JSON headers and has a ten-second timeout, defined by `_requestTimeout`.

If the server cannot be reached or takes too long, the `TimeoutException` and `http.ClientException` handlers convert the technical problem into an `AuthServiceException` with a message that can be shown to the user. If the backend returns status 400, 401, or 403, the method returns `null`, which represents an incorrect account or password. Other unsuccessful status codes produce an exception because they indicate an unexpected integration or server problem.

For a successful HTTP response, `_decodeObject` decodes the response body as UTF-8 JSON and checks that the result is a `Map<String, dynamic>`. Back in `signIn`, the code checks `body['success']`, then validates the `data`, `token`, and `user` fields. It also verifies that the user's `id`, `username`, and `role` have the expected types. An inactive account returns `null`.

The role string returned by the backend is converted into the `UserRole` enum by `userRoleFromApiValue` in `user_role.dart`. For example, `REVIEWER` becomes `UserRole.reviewer`. The validated values are then used to create an `AuthSession`, which contains the user ID, username, role, and access token.

Finally, the actual account role is compared with `expectedRole`. If the roles do not match, `signOut(session)` is called to invalidate the token, and `null` is returned so that the user cannot enter the wrong role area. If the roles match, the completed `AuthSession` is returned to the login screen, allowing the application to open the correct role-specific interface.

## 2. One well-designed part and one part that could be improved

### Well-designed part

The role-mismatch handling is particularly well designed. After the backend returns a valid token, `signIn` does not rely only on the role selected in the interface. It converts the role returned by the server and compares `actualRole` with `expectedRole`. If they differ, the code calls `signOut(session)` before returning `null`.

This matters because the backend role is the trusted value. A user selecting “Administrator” in the interface must not gain administrator access if the account is actually a participant. Logging out the mismatched session also prevents an unwanted token from remaining valid. The code therefore supports both usability and access control instead of treating the role selector as proof of permission.

### Part that could be improved

The response validation inside `signIn` could be improved. The method directly reads many string keys such as `success`, `data`, `token`, `user`, `id`, `username`, `role`, and `isActive`. This makes `signIn` fairly long and closely tied to the exact JSON structure returned by the backend.

This matters because a future API change would require a developer to find and update several checks inside the authentication logic. It also makes the main login flow harder to scan because HTTP communication, JSON validation, role conversion, and session construction are all handled in the same method. A separate response model, such as `LoginResponse.fromJson`, could validate and convert the JSON in one place.

## 3. One change I would make with an extra week

I would introduce typed data-transfer models for the login response. For example, a `LoginResponse` class could contain a token and an `AuthUser` object, while factory methods such as `LoginResponse.fromJson` and `AuthUser.fromJson` would be responsible for checking required fields and converting the API role.

The expected effect is that `signIn` would become shorter and easier to understand. Its main steps would be clearer: send the request, parse a response model, compare the role, and return a session. The parsing code could also be unit-tested independently with missing fields, invalid role values, inactive accounts, and malformed responses. If the backend response changes, most updates would be made in the response model rather than throughout the service.

One possible disadvantage is that this change adds more classes and files to a relatively small project. Developers would need to move between the service and model files when following the login process. If the API remains very small and stable, the additional structure could feel more complex than the current direct approach.

## 4. Maintainability from another developer's perspective

One aspect that would make maintenance easier is the `AuthService` interface. The user interface depends on the abstract operations `signIn`, `signOut`, and `close`, rather than depending on the details of `http.Client`. This makes the responsibility of the service clear and allows a mock implementation to be supplied during tests. The custom `AuthServiceException` also gives the rest of the application one consistent type for authentication errors.

One aspect that could make maintenance harder is the use of `null` for several different login failures. `signIn` returns `null` for an incorrect password, a 400/401/403 response, an inactive account, `success` not being true, and a role mismatch. Six months later, another developer may not know which condition occurred, and the interface can only display the same general error.

A more explicit result type would improve this. For example, `SignInResult` could distinguish `invalidCredentials`, `inactiveAccount`, `roleMismatch`, and `success`. This would make the behaviour easier to modify and would allow clearer messages without asking the UI to interpret HTTP status codes. However, the current interface and exception separation still provide a useful starting point: expected account failures return no session, while unexpected technical failures throw `AuthServiceException`.

