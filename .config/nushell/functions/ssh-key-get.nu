const SSH_KEY_FOLDER_ID = "844ed567-2300-4bfd-a2ef-b51d0143d317"

def ssh-key-get [name: string] {
    bw-require-usable

    let item_id = (
        ^bw list items --folderid $SSH_KEY_FOLDER_ID
        | from json
        | where name == $name
        | get -o 0.id
    )

    if $item_id == null {
        error make { msg: $"Item '($name)' not found in SSH keys folder" }
    }

    ^bw get item $item_id
}
