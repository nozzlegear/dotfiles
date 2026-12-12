const SSH_KEY_FOLDER_ID = "844ed567-2300-4bfd-a2ef-b51d0143d317"

def ssh-key-list [] {
    bw-require-usable

    ^bw list items --folderid $SSH_KEY_FOLDER_ID
    | from json
    | each {|item|
        {
            name: $item.name
            fingerprint: ($item.fields | where name == "Fingerprint" | get -o 0.value)
        }
    }
    | to json -r
}
