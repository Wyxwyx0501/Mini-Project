# Campus Activities

A desktop-first, responsive Flutter Web front end for a campus activity
platform. The current phase includes role-aware demo authentication, the shared
application shell, activity discovery, pagination, search, registration states,
and activity details.

## Run locally

```shell
flutter pub get
flutter run -d chrome
```

## Demo accounts

Select the matching role before signing in. Every demo account uses the password
`demo123`.

| Role | Username |
| --- | --- |
| Participant | `participant` |
| Organizer | `organizer` |
| Reviewer | `reviewer` |
| Administrator | `administrator` |

Selecting a role that does not match the account returns the generic message
`Incorrect account or password.` This matches the planned server-authoritative
role behavior without exposing account details.

## Verification

```shell
flutter analyze
flutter test
flutter build web --release
```

The generated release site is written to `build/web`.
