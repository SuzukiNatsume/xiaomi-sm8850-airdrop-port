// Build: CGO_ENABLED=0 GOOS=linux GOARCH=arm64 go build -trimpath -ldflags="-s -w" -o ../ksu_module_v2/bin/ampdu ampdu.go
// stdin/stdout filter. Exit 2 for unsupported snapshots, 3 for already enabled.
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
	inserted, enabled, amsdu, ra := false, false, false, false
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
			ra = kind == 1
		}
		if id == target {
			check(kind <= 1)
			enabled = kind == 1
			kind = 1
			inserted = true
		}
		if id > target && !inserted {
			out = binary.AppendUvarint(out, (target-prev)<<3|1)
			prev = target
			inserted = true
			outputCount++
		}
		out = binary.AppendUvarint(out, (id-prev)<<3|kind)
		out = append(out, before[:len(before)-len(flags)]...)
		prev = id
	}
	check(len(flags) == 0 && inserted && amsdu && ra)
	if enabled {
		os.Exit(3)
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
