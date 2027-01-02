# what there is to do
default:
    @just --list

# the version of the apps, v{yy}.{m}.{d}-alpha.{HMM}: shows it and the next one; --apply writes the next one into native/VERSION
calver *args:
    @native/scripts/calver {{args}}

# builds an app into native/dist: just app one (maus, grok, open, one, desk, all)
app name="one":
    native/scripts/app.sh {{quote(name)}}

# an app for one oracle alone, with its name and its picture: just solo demo-co/solis-oracle, and --install puts it into ~/Applications
solo oracle *args:
    native/scripts/solo.sh {{quote(oracle)}} {{args}}

# Oracle Desk on made-up computers, nothing of yours: just demo, or just demo --lang th
demo *args:
    cd native && swift run -c release --scratch-path .build-release OracleDesk --demo {{args}}

# presses its way through the real app and counts what fails: just check desk (apps, sleep, context, canvas, tasks, …)
check name="desk":
    cd native && swift build -c release --scratch-path .build-release --product OracleDesk && swift build -c release --scratch-path .build-release --product OracleOne
    cd native && EXE="$PWD/.build-release/release/OracleDesk" ONE="$PWD/.build-release/release/OracleOne" scripts/{{quote(name)}}.sh

# a picture of Oracle Desk on made-up data: just picture first.png, or with steps: just picture two.png "watch=Solis;wait=1;beside=Homekeeper;wait=1"
picture file steps="wait=.1" size="760x820" *args:
    cd native && .build-release/release/OracleDesk --demo --plugins none --size {{size}} --limit 60 {{args}} --do "settled;wait=.4;"{{quote(steps)}}";shot="{{quote(absolute_path(file))}}

# --- a computer for a team of oracles (Linux with Docker; how it works: box/README.md)

# what a bare Ubuntu needs: git, just, Docker
setup:
    box/setup.sh

# reads a team charter and says who would be in the box
charter file="box/teams/garden.yaml":
    python3 box/team.py {{quote(file)}} --check

# a box with everybody in a charter; KEY is the public ssh key of the Mac with the app: just up garden my-team.yaml mac.pub
up name file key *args:
    box/box.sh up {{quote(name)}} --team {{quote(file)}} --key {{quote(key)}} {{args}}

# who is new in the charter moves in
team name file:
    box/box.sh team {{quote(name)}} {{quote(file)}}

# signs Claude Code in, in this terminal
login name:
    box/box.sh login {{quote(name)}}

# what runs, and the lines the app needs
status name="":
    box/box.sh status {{ if name == "" { "" } else { quote(name) } }}

# takes the box away, its home stays
down name:
    box/box.sh down {{quote(name)}}

# does it work from nothing? just fresh docker, or just fresh vm (a bare Ubuntu in a virtual machine)
fresh how="docker" file="box/teams/garden.yaml":
    box/fresh.sh {{quote(how)}} {{quote(file)}}
