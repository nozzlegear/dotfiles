const BW_LOCKED_NON_TTY_HELP = "Bitwarden vault is locked and stdin is not a terminal, so `bw` cannot prompt for the master password. Run `bw unlock --raw` and export the result as BW_SESSION, then retry."

def bw-status [] {
    ^bw status | from json | get -o status
}

def bw-require-usable [] {
    let status = (bw-status)

    if $status == "unlocked" { return }

    if $status == "locked" {
        if (is-terminal --stdin) { return }
        error make { msg: $BW_LOCKED_NON_TTY_HELP }
    }

    if $status == "unauthenticated" {
        error make { msg: "Bitwarden is not logged in. Run `bw login` first." }
    }

    error make { msg: ("Unable to determine Bitwarden status; `bw status` returned: " + ($status | describe)) }
}
