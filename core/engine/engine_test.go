package engine

import (
	"context"
	"crypto/ed25519"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"net/url"
	"testing"
	"time"

	"github.com/getlantern/soar"
)

// End to end against a real Soar server on loopback.
func TestProxiesThroughTunnel(t *testing.T) {
	want := make([]byte, 60000)
	rand.Read(want)
	web := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method == http.MethodPost {
			io.Copy(w, r.Body)
			return
		}
		w.Write(want)
	}))
	defer web.Close()
	tlsWeb := httptest.NewTLSServer(web.Config.Handler)
	defer tlsWeb.Close()

	pub, priv, _ := ed25519.GenerateKey(rand.Reader)
	pc, err := net.ListenPacket("udp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go soar.Serve(ctx, pc, soar.ServerConfig{Zone: "t.example.com", PrivateKey: priv,
		Dial: (&net.Dialer{}).DialContext})

	err = Start(Options{Zone: "t.example.com", Key: base64.StdEncoding.EncodeToString(pub),
		Resolvers: pc.LocalAddr().String(), CacheFile: t.TempDir() + "/resolvers", SocksPort: 18080, HTTPPort: 18081,
		Probe: web.Listener.Addr().String()})
	if err != nil {
		t.Fatal(err)
	}
	defer Stop()

	check := func(name string, c *http.Client, u string) {
		res, err := c.Get(u)
		if err != nil {
			t.Fatalf("%s: %v", name, err)
		}
		defer res.Body.Close()
		got, err := io.ReadAll(res.Body)
		if err != nil || sha256.Sum256(got) != sha256.Sum256(want) {
			t.Fatalf("%s: got %d bytes, err %v", name, len(got), err)
		}
		t.Log(name, "ok")
	}
	hp, _ := url.Parse("http://127.0.0.1:18081")
	viaHTTP := func() *http.Transport {
		tr := tlsWeb.Client().Transport.(*http.Transport).Clone()
		tr.Proxy = http.ProxyURL(hp)
		return tr
	}
	check("plain HTTP", &http.Client{Transport: viaHTTP(), Timeout: 30 * time.Second}, web.URL)
	check("HTTPS CONNECT", &http.Client{Transport: viaHTTP(), Timeout: 30 * time.Second}, tlsWeb.URL)

	sp, _ := url.Parse("socks5://127.0.0.1:18080")
	check("SOCKS5", &http.Client{Transport: &http.Transport{Proxy: http.ProxyURL(sp)}, Timeout: 30 * time.Second}, web.URL)

	if s := Snapshot(); s.State != "connected" || s.Down < 60000 {
		t.Fatalf("status %+v", s)
	}
	if p := Snapshot().Paths; len(p) != 1 || p[0].State != "working" || p[0].Address != pc.LocalAddr().String() {
		t.Fatalf("paths %+v", p)
	}
	Stop()
	if s := Snapshot(); s.State != "stopped" {
		t.Fatalf("status after stop %+v", s)
	}
	// Ports must be free again for a reconnect.
	l, err := net.Listen("tcp", "127.0.0.1:18080")
	if err != nil {
		t.Fatal(err)
	}
	l.Close()
}

func TestInput(t *testing.T) {
	if _, err := parseKey("nonsense"); err == nil {
		t.Fatal("bad key accepted")
	}
	got := parseResolvers("8.8.8.8, 1.1.1.1:5353\n2001:db8::1")
	if len(got) != 3 || got[0] != "8.8.8.8:53" || got[1] != "1.1.1.1:5353" || got[2] != "[2001:db8::1]:53" {
		t.Fatal(got)
	}
}
