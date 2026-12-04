plant() { # name file old new
  python3 -I - "$2" "$3" "$4" <<'PY'
import sys
p, old, new = sys.argv[1:4]
s = open(p).read(); assert s.count(old) == 1, (p, s.count(old)); open(p, "w").write(s.replace(old, new))
PY
  echo "## $1"; unit | grep -E "×|Tests "; wunit | grep -E "×|Tests "; db | grep -E "×|Tests "
  cp $N/api.keep $API; cp $N/worker.keep $WRK
  sha256sum -c <(cd $N && sha256sum api.keep worker.keep | sed "s#api.keep#$API#; s#worker.keep#$WRK#") | tr '\n' ' '; echo
}
