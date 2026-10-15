if status is-interactive
    # Commands to run in interactive sessions can go here
end

if test -x /opt/homebrew/bin/brew
    eval (/opt/homebrew/bin/brew shellenv)
end

if test -x ~/.local/bin/mise
    ~/.local/bin/mise activate fish | source
end
