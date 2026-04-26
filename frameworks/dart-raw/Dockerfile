FROM dart:stable AS build

WORKDIR /app
COPY pubspec.yaml .
RUN dart pub get

COPY . .
RUN dart compile exe bin/server.dart -o server

FROM ubuntu:24.04

# Install any necessary runtime libs
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY --from=build /app/server .

EXPOSE 8080
ENTRYPOINT ["/app/server"]
