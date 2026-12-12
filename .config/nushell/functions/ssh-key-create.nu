const SSH_KEY_FOLDER_ID = "844ed567-2300-4bfd-a2ef-b51d0143d317"
const SSH_KEY_ALGORITHMS = ["ed25519" "ecdsa-256" "ecdsa-384"]

def ssh-key-create [
    name: string
    comment?: string
    --algorithm (-a): string
] {
    bw-require-usable

    let comment = if ($comment | is-empty) { $name } else { $comment }

    let algorithm = if $algorithm == null {
        let chosen = (
            $SSH_KEY_ALGORITHMS
            | str join "\n"
            | ^sk --ansi -p "Select SSH key algorithm:"
            | complete
        )
        if $chosen.exit_code != 0 {
            error make { msg: "No algorithm selected" }
        }
        $chosen.stdout | str trim
    } else {
        $algorithm
    }

    if ($algorithm | is-empty) {
        error make { msg: "No algorithm selected" }
    }

    if $algorithm not-in $SSH_KEY_ALGORITHMS {
        error make { msg: $"Unknown algorithm '($algorithm)'; expected one of: ($SSH_KEY_ALGORITHMS | str join ', ')" }
    }

    let keygen_args = match $algorithm {
        "ecdsa-256" => ["-t" "ecdsa" "-b" "256"]
        "ecdsa-384" => ["-t" "ecdsa" "-b" "384"]
        _ => ["-t" $algorithm]
    }

    let tmpdir = (mktemp -d)
    try {
        ^ssh-keygen -q ...$keygen_args -f $"($tmpdir)/($name)" -C $comment -N ""

        let pubkey_path = $"($tmpdir)/($name).pub"
        let fingerprint = (^ssh-keygen -lf $pubkey_path | str trim | parse -r '^\S+\s+(\S+)' | get -o 0.capture0)

        let payload = {
            name: $name
            object: "item"
            folderId: $SSH_KEY_FOLDER_ID
            secureNote: { type: 0 }
            fields: [
                { name: "Private key", type: 1, value: (open --raw $"($tmpdir)/($name)") }
                { name: "Public key", type: 0, value: (open --raw $pubkey_path) }
                { name: "Fingerprint", type: 0, value: $fingerprint }
            ]
        } | to json -r

        # `bw create` takes the encoded JSON as an argument; piping it would
        # consume stdin and break `bw`'s master password prompt when locked.
        let encoded = ($payload | ^bw encode | str trim)
        ^bw create item $encoded | ignore
    } catch {|e|
        error make { msg: $"Failed to create SSH key '($name)': ($e.msg)" }
    } finally {
        rm -rf $tmpdir
    }

    print ("SSH key '" + $name + "' (algorithm: " + $algorithm + ") created and saved to Bitwarden")
}
