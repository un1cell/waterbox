package engine

import (
	"bufio"
	"context"
	"encoding/binary"
	"io"
	"net"
	"net/http"
	"net/http/httputil"
	"strconv"
	"time"
)

func (t *tunnel) serveSocks(ctx context.Context) {
	for {
		c, err := t.socks.Accept()
		if err != nil {
			if ctx.Err() != nil {
				return
			}
			select {
			case <-ctx.Done():
				return
			case <-time.After(200 * time.Millisecond):
				continue
			}
		}
		if t.track(c) {
			go t.handleSocks(ctx, c)
		}
	}
}

// socksTarget reads a SOCKS5 greeting and CONNECT request (RFC 1928).
func socksTarget(r *bufio.Reader, w io.Writer) (string, bool) {
	read := func(n int) []byte {
		b := make([]byte, n)
		if _, err := io.ReadFull(r, b); err != nil {
			return nil
		}
		return b
	}
	h := read(2)
	if h == nil || h[0] != 5 || read(int(h[1])) == nil {
		return "", false
	}
	if _, err := w.Write([]byte{5, 0}); err != nil {
		return "", false
	}
	req := read(4)
	if req == nil || req[0] != 5 {
		return "", false
	}
	if req[1] != 1 { // only CONNECT: Soar carries TCP
		w.Write([]byte{5, 7, 0, 1, 0, 0, 0, 0, 0, 0})
		return "", false
	}
	var host string
	switch req[3] {
	case 1, 4:
		n := 4
		if req[3] == 4 {
			n = 16
		}
		ip := read(n)
		if ip == nil {
			return "", false
		}
		host = net.IP(ip).String()
	case 3:
		l := read(1)
		if l == nil {
			return "", false
		}
		name := read(int(l[0]))
		if name == nil {
			return "", false
		}
		host = string(name)
	default:
		return "", false
	}
	p := read(2)
	if p == nil {
		return "", false
	}
	return net.JoinHostPort(host, strconv.Itoa(int(binary.BigEndian.Uint16(p)))), true
}

func (t *tunnel) handleSocks(ctx context.Context, c net.Conn) {
	defer t.untrack(c)
	r := bufio.NewReader(c)
	c.SetDeadline(time.Now().Add(30 * time.Second))
	addr, ok := socksTarget(r, c)
	if !ok {
		return
	}
	c.SetDeadline(time.Time{})
	remote, err := t.dial(ctx, addr)
	if err != nil {
		c.Write([]byte{5, 1, 0, 1, 0, 0, 0, 0, 0, 0})
		return
	}
	if _, err := c.Write([]byte{5, 0, 0, 1, 0, 0, 0, 0, 0, 0}); err != nil {
		remote.Close()
		return
	}
	t.relay(c, r, remote)
}

type counter struct {
	w io.Writer
	n interface{ Add(int64) int64 }
}

func (c counter) Write(b []byte) (int, error) {
	n, err := c.w.Write(b)
	c.n.Add(int64(n))
	return n, err
}

func closeWrite(c net.Conn) {
	if h, ok := c.(interface{ CloseWrite() error }); ok {
		h.CloseWrite()
		return
	}
	c.Close()
}

func (t *tunnel) relay(local net.Conn, fromLocal io.Reader, remote net.Conn) {
	if !t.track(remote) {
		return
	}
	defer t.untrack(remote)
	done := make(chan struct{})
	go func() {
		io.Copy(counter{remote, &t.up}, fromLocal)
		closeWrite(remote)
		close(done)
	}()
	io.Copy(counter{local, &t.down}, remote)
	closeWrite(local)
	<-done
}

// httpHandler serves CONNECT (HTTPS) and plain HTTP proxy requests.
func (t *tunnel) httpHandler() http.Handler {
	forward := &httputil.ReverseProxy{
		Rewrite: func(*httputil.ProxyRequest) {},
		Transport: &http.Transport{
			DialContext: func(ctx context.Context, _, addr string) (net.Conn, error) {
				return t.dial(ctx, addr)
			},
			IdleConnTimeout: 30 * time.Second,
		},
	}
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodConnect {
			if !r.URL.IsAbs() {
				http.Error(w, "Waterbox proxy", http.StatusBadRequest)
				return
			}
			forward.ServeHTTP(w, r)
			return
		}
		remote, err := t.dial(r.Context(), r.Host)
		if err != nil {
			http.Error(w, "tunnel unavailable", http.StatusBadGateway)
			return
		}
		hj, ok := w.(http.Hijacker)
		if !ok {
			remote.Close()
			return
		}
		c, rw, err := hj.Hijack()
		if err != nil {
			remote.Close()
			return
		}
		if !t.track(c) {
			remote.Close()
			return
		}
		defer t.untrack(c)
		c.SetDeadline(time.Time{})
		if _, err := io.WriteString(c, "HTTP/1.1 200 Connection Established\r\n\r\n"); err != nil {
			remote.Close()
			return
		}
		t.relay(c, rw.Reader, remote)
	})
}
