FROM ubuntu:24.04 AS build
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    build-essential autoconf libtool libssl-dev git ca-certificates
WORKDIR /app
COPY 3rd/skyext ./3rd/skyext
RUN make -C 3rd/skyext/example -j4 skyext_build
COPY server ./server
RUN sh server/schema.sh && sh server/prepare.sh

FROM ubuntu:24.04
WORKDIR /app
COPY --from=build /app/3rd/skyext/bin/skynet ./3rd/skyext/bin/
COPY --from=build /app/3rd/skyext/cservice ./3rd/skyext/cservice
COPY --from=build /app/3rd/skyext/luaclib ./3rd/skyext/luaclib
COPY --from=build /app/3rd/skyext/lualib ./3rd/skyext/lualib
COPY --from=build /app/3rd/skyext/service ./3rd/skyext/service
COPY --from=build /app/3rd/skyext/skynet/cservice ./3rd/skyext/skynet/cservice
COPY --from=build /app/3rd/skyext/skynet/luaclib ./3rd/skyext/skynet/luaclib
COPY --from=build /app/3rd/skyext/skynet/lualib ./3rd/skyext/skynet/lualib
COPY --from=build /app/3rd/skyext/skynet/service ./3rd/skyext/skynet/service
COPY --from=build /app/server ./server
COPY shared ./shared
ENV MONGO_HOST=mongo MONGO_PORT=27017
USER 65534:65534
ENTRYPOINT ["./3rd/skyext/bin/skynet","server/config"]
