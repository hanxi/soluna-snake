FROM debian:bookworm-slim AS build
RUN apt-get update && apt-get install -y --no-install-recommends build-essential git ca-certificates autoconf libtool
ARG SKYNET_REV=2d1f991a27bfc5f686cb5f589b05322500c5279e
WORKDIR /app
RUN git init -q && git remote add origin https://github.com/cloudwu/skynet.git && \
    git fetch --depth=1 origin "$SKYNET_REV" && git checkout --detach FETCH_HEAD && \
    git submodule update --init --recursive && make -j4 linux
COPY server/prepare.sh /prepare.sh
RUN sh /prepare.sh

FROM debian:bookworm-slim
WORKDIR /app
COPY --from=build /app/skynet ./
COPY --from=build /app/cservice ./cservice
COPY --from=build /app/luaclib ./luaclib
COPY --from=build /app/lualib ./lualib
COPY --from=build /app/service ./service
COPY server/config server/*.lua ./server/
COPY shared ./shared
USER 65534:65534
ENTRYPOINT ["./skynet","server/config"]
