alias n='nvim'
alias d='dock'

alias claude='bash ~/scripts/claude.sh'
alias open_proj='bash ~/scripts/open_proj.sh'

export EDITOR="nvim"

export PATH="$HOME/bin:$PATH"
export PATH="/opt/nvim-linux64/bin:$PATH"
export PATH="/usr/local/go/bin:$PATH"

eval $(keychain --quiet --agents ssh --eval id_rsa)
