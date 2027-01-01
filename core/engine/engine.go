// Package engine runs a Soar DNS tunnel behind a local SOCKS5 and HTTP proxy.
package engine

import (
	"context"
	"crypto/ed25519"
	"encoding/base64"
	"encoding/hex"
	"errors"
	"net"
	"net/http"
	"os"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"time"

	"github.com/getlantern/soar"
)

// Options are the user's settings.
type Options struct {
	Zone      string `json:"zone"`
	Key       string `json:"key"`       // server public key, base64 or hex
	Resolvers string `json:"resolvers"` // separated by commas, spaces or new lines
	Discovery bool   `json:"discovery"`
	Country   string `json:"country"`
	Transport string `json:"transport"` // "auto" (default), "on", "only" or "off": use of TCP/53
	SocksPort int    `json:"socksPort"`
	HTTPPort  int    `json:"httpPort"`
	CacheFile string `json:"cacheFile"` // remembers resolvers that worked
	Probe     string `json:"-"`         // destination dialed to establish the first session
}

// fileCache implements soar.ResolverCache.
type fileCache string

func (f fileCache) Load() []string {
	b, err := os.ReadFile(string(f))
	if err != nil {
		return nil
	}
	return strings.Fields(string(b))
}

func (f fileCache) Store(r []string) {
	if len(r) > 0 {
		os.WriteFile(string(f), []byte(strings.Join(r, "\n")), 0o600)
	}
}

// Status is a snapshot for the UI.
type Status struct {
	State     string `json:"state"` // stopped, connecting, connected
	Up        int64  `json:"up"`
	Down      int64  `json:"down"`
	Resolvers int    `json:"resolvers"` // resolvers currently carrying the tunnel
	RTTMillis int64  `json:"rtt"`
	Paths     []Path `json:"paths,omitempty"`
}

// Path is how one resolver is doing.
type Path struct {
	Address   string `json:"address"`
	Transport string `json:"transport"` // udp or tcp
	State     string `json:"state"`     // working, paused, testing, noreply
	RTTMillis int64  `json:"rtt"`
	Loss      int    `json:"loss"`  // percent
	Found     bool   `json:"found"` // added by discovery
}

type tunnel struct {
	client    *soar.Client
	socks     net.Listener
	web       *http.Server
	cancel    context.CancelFunc
	connected atomic.Bool
	up, down  atomic.Int64

	mu    sync.Mutex
	conns map[net.Conn]struct{}
}

var (
	mu  sync.Mutex
	cur *tunnel
)

func parseKey(s string) (ed25519.PublicKey, error) {
	s = strings.TrimSpace(s)
	if b, err := hex.DecodeString(s); err == nil && len(b) == ed25519.PublicKeySize {
		return b, nil
	}
	s = strings.TrimRight(s, "=")
	for _, enc := range []*base64.Encoding{base64.RawStdEncoding, base64.RawURLEncoding} {
		if b, err := enc.DecodeString(s); err == nil && len(b) == ed25519.PublicKeySize {
			return b, nil
		}
	}
	return nil, errors.New("The server public key is not valid. Paste the whole key.")
}

func parseResolvers(s string) []string {
	var out []string
	for _, f := range strings.FieldsFunc(s, func(r rune) bool { return strings.ContainsRune(", ;\n\r\t", r) }) {
		if _, _, err := net.SplitHostPort(f); err != nil {
			f = net.JoinHostPort(strings.Trim(f, "[]"), "53")
		}
		out = append(out, f)
	}
	return out
}

// Start brings up the tunnel and proxies, replacing any running one.
func Start(o Options) error {
	mu.Lock()
	defer mu.Unlock()
	stopLocked()

	key, err := parseKey(o.Key)
	if err != nil {
		return err
	}
	zone := strings.Trim(strings.TrimSpace(o.Zone), ".")
	if zone == "" {
		return errors.New("Enter the tunnel domain.")
	}
	resolvers := parseResolvers(o.Resolvers)
	if len(resolvers) == 0 && !o.Discovery {
		return errors.New("Add a resolver or turn on discovery.")
	}
	discovery := soar.Discovery{Enabled: o.Discovery, Country: o.Country}
	if o.CacheFile != "" {
		discovery.Cache = fileCache(o.CacheFile)
	}
	client, err := soar.NewClient(soar.Config{
		TCP:       o.Transport,
		Zone:      zone,
		ServerKey: key,
		Resolvers: resolvers,
		Discovery: discovery,
	})
	if err != nil {
		return err
	}
	ctx, cancel := context.WithCancel(context.Background())
	t := &tunnel{client: client, cancel: cancel, conns: map[net.Conn]struct{}{}}

	// Loopback only: other devices on the network must not be able to use the proxy.
	t.socks, err = net.Listen("tcp", net.JoinHostPort("127.0.0.1", strconv.Itoa(o.SocksPort)))
	if err != nil {
		t.close()
		return errors.New("SOCKS port is busy. Choose another one.")
	}
	web, err := net.Listen("tcp", net.JoinHostPort("127.0.0.1", strconv.Itoa(o.HTTPPort)))
	if err != nil {
		t.close()
		return errors.New("HTTP port is busy. Choose another one.")
	}
	t.web = &http.Server{Handler: t.httpHandler(), ReadHeaderTimeout: 30 * time.Second}
	go t.web.Serve(web)
	go t.serveSocks(ctx)

	probe := o.Probe
	if probe == "" {
		probe = "www.gstatic.com:80"
	}
	go t.connect(ctx, probe)
	cur = t
	return nil
}

func (t *tunnel) connect(ctx context.Context, probe string) {
	for ctx.Err() == nil {
		c, err := t.dial(ctx, probe)
		if err == nil {
			c.Close()
			return
		}
		select {
		case <-ctx.Done():
		case <-time.After(2 * time.Second):
		}
	}
}

func (t *tunnel) dial(ctx context.Context, addr string) (net.Conn, error) {
	ctx, cancel := context.WithTimeout(ctx, 45*time.Second)
	defer cancel()
	c, err := t.client.DialContext(ctx, "tcp", addr)
	if err == nil {
		t.connected.Store(true)
	}
	return c, err
}

// Stop closes the proxies and the tunnel.
func Stop() {
	mu.Lock()
	defer mu.Unlock()
	stopLocked()
}

func stopLocked() {
	if cur != nil {
		cur.close()
		cur = nil
	}
}

func (t *tunnel) close() {
	t.cancel()
	if t.socks != nil {
		t.socks.Close()
	}
	if t.web != nil {
		t.web.Close()
	}
	t.mu.Lock()
	for c := range t.conns {
		c.Close()
	}
	t.conns = nil
	t.mu.Unlock()
	t.client.Close()
}

// track registers c so that Stop can close it. It reports false after Stop.
func (t *tunnel) track(c net.Conn) bool {
	t.mu.Lock()
	defer t.mu.Unlock()
	if t.conns == nil {
		c.Close()
		return false
	}
	t.conns[c] = struct{}{}
	return true
}

func (t *tunnel) untrack(c net.Conn) {
	t.mu.Lock()
	delete(t.conns, c)
	t.mu.Unlock()
	c.Close()
}

// Snapshot reports the current state.
func Snapshot() Status {
	mu.Lock()
	t := cur
	mu.Unlock()
	if t == nil {
		return Status{State: "stopped"}
	}
	s := Status{State: "connecting", Up: t.up.Load(), Down: t.down.Load()}
	var rtt time.Duration
	for _, p := range t.client.PathStats() {
		path := Path{Address: p.Resolver, Transport: p.Transport, State: "testing",
			RTTMillis: p.RTT.Milliseconds(), Loss: int(p.Loss*100 + 0.5), Found: p.Candidate}
		switch {
		case p.Verified && !p.Suspended:
			path.State = "working"
		case p.Verified:
			path.State = "paused"
		case p.Loss > 0:
			path.State = "noreply"
		}
		s.Paths = append(s.Paths, path)
		if p.Verified && !p.Suspended {
			s.Resolvers++
			if rtt == 0 || p.RTT < rtt {
				rtt = p.RTT
			}
		}
	}
	s.RTTMillis = rtt.Milliseconds()
	if t.connected.Load() && s.Resolvers > 0 {
		s.State = "connected"
	}
	return s
}
