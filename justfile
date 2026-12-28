# what there is to do
default:
    @just --list

# the version of the apps, v{yy}.{m}.{d}-alpha.{HMM}: shows it and the next one; --apply writes the next one into native/VERSION
calver *args:
    @native/scripts/calver {{args}}

# builds an app into native/dist: just app one (maus, grok, open, one, desk, all)
app name="one":
    native/scripts/app.sh {{name}}
