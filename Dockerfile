# The online game server. It needs only the rules and the network code, so it
# is built with plain Dart instead of the whole Flutter SDK.
FROM dart:stable AS build
WORKDIR /app
COPY lib/engine lib/engine
COPY lib/net/hub.dart lib/net/lan_code.dart lib/net/server.dart lib/net/
COPY bin bin
RUN printf 'name: boardgames\npublish_to: none\nenvironment:\n  sdk: ^3.6.0\n' > pubspec.yaml \
 && dart pub get \
 && dart compile exe bin/server.dart -o server

FROM scratch
COPY --from=build /runtime/ /
COPY --from=build /app/server /server
CMD ["/server"]
