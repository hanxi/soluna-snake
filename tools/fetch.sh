# Fetch pinned sources into the build directory. Never update an existing checkout.
fetch_dep() {
    local path=$1 repo=$2 rev=$3
    if [[ ! -e "$path/.git" ]]; then
        git init -q "$path"
        git -C "$path" fetch -q --depth=1 "https://github.com/$repo.git" "$rev"
        git -C "$path" checkout -q --detach FETCH_HEAD
    fi
    test "$(git -C "$path" rev-parse HEAD)" = "$rev"
}
