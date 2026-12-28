// Build: CGO_ENABLED=0 GOOS=linux GOARCH=arm64 go build -trimpath -ldflags="-s -w" -o ../ksu_module_v2/bin/ampdu ampdu.go
// stdin/stdout filter. Exit 2 for unsupported snapshots, 3 for no change.
package main

import (
	"bytes"
	"compress/flate"
	"encoding/binary"
	"io"
	"os"
)

const target = 45768304
const limit = 1 << 20

func check(ok bool) {
	if !ok {
		os.Exit(2)
	}
}
func take(p *[]byte, n uint64) []byte {
	check(n <= uint64(len(*p)))
	v := (*p)[:n]
	*p = (*p)[n:]
	return v
}
func num(p *[]byte) uint64  { v, n := binary.Uvarint(*p); check(n > 0); *p = (*p)[n:]; return v }
func blob(p *[]byte) []byte { n := num(p); return take(p, n) }
func read(r io.Reader) []byte {
	v, e := io.ReadAll(io.LimitReader(r, limit))
	check(e == nil && len(v) < limit)
	return v
}
func main() {
	check(len(os.Args) <= 2)
	mode := "11" // No arguments replay the v2.4 patch for backup migration.
	if len(os.Args) == 2 {
		mode = os.Args[1]
	}
	switch mode {
	case "00", "01", "10", "11", "inspect":
	default:
		check(false)
	}
	var wantAmpdu, wantRA uint64
	if mode != "inspect" {
		wantAmpdu, wantRA = uint64(mode[0]-'0'), uint64(mode[1]-'0')
	}
	current := []byte("00")
	data := read(os.Stdin)
	p := data
	check(bytes.Equal(take(&p, 8), []byte{1, 0, 0, 0, 0, 0, 0, 0}))
	header := blob(&p)
	check(num(&header) == 10 && bytes.HasPrefix(blob(&header), []byte(" mosey_app_android#com.google.android.mosey ")))
	prefix := data[:len(data)-len(p)]
	raw := bytes.NewReader(blob(&p))
	check(len(p) == 0)
	z := flate.NewReader(raw)
	flags := read(z)
	check(z.Close() == nil && raw.Len() == 0)
	count := num(&flags)
	check(count > 0 && count < 10000)
	var out []byte
	outputCount := count
	var prev uint64
	inserted, changed, amsdu, ra := false, false, false, false
	for j := uint64(0); j < count; j++ {
		token := num(&flags)
		id := prev + (token >> 3)
		kind := token & 7
		check(id > prev && id < 1<<32)
		before := flags
		switch kind {
		case 0, 1:
		case 2:
			num(&flags)
		case 5:
			blob(&flags)
		default:
			check(false)
		}
		if id == 45768303 {
			amsdu = kind == 1
		}
		if id == 45768306 {
			check(kind <= 1)
			ra = true
			current[1] += byte(kind)
			changed = changed || kind != wantRA
			kind = wantRA
		}
		if id == target {
			check(kind <= 1)
			current[0] += byte(kind)
			changed = changed || kind != wantAmpdu
			kind = wantAmpdu
			inserted = true
		}
		if wantAmpdu == 1 && id > target && !inserted {
			out = binary.AppendUvarint(out, (target-prev)<<3|1)
			prev = target
			inserted = true
			changed = true
			outputCount++
		}
		out = binary.AppendUvarint(out, (id-prev)<<3|kind)
		out = append(out, before[:len(before)-len(flags)]...)
		prev = id
	}
	check(len(flags) == 0 && amsdu && ra)
	if mode == "inspect" {
		_, e := os.Stdout.Write(append(current, '\n'))
		check(e == nil)
		return
	}
	if !changed {
		if len(os.Args) == 1 {
			os.Exit(3)
		}
		_, e := os.Stdout.Write(data)
		check(e == nil)
		return
	}
	var buf bytes.Buffer
	w, e := flate.NewWriter(&buf, flate.DefaultCompression)
	check(e == nil)
	_, e = w.Write(append(binary.AppendUvarint(nil, outputCount), out...))
	check(e == nil && w.Close() == nil)
	result := binary.AppendUvarint(prefix[:len(prefix):len(prefix)], uint64(buf.Len()))
	_, e = os.Stdout.Write(append(result, buf.Bytes()...))
	check(e == nil)
}
