// Command bridge exposes the engine to Swift as a C library.
package main

/*
#include <stdlib.h>
*/
import "C"

import (
	"encoding/json"
	"unsafe"

	"waterbox/core/engine"
)

// WBStart takes engine.Options as JSON. It returns NULL on success, or an
// error message to free with WBFree.
//
//export WBStart
func WBStart(options *C.char) *C.char {
	var o engine.Options
	err := json.Unmarshal([]byte(C.GoString(options)), &o)
	if err == nil {
		err = engine.Start(o)
	}
	if err != nil {
		return C.CString(err.Error())
	}
	return nil
}

//export WBStop
func WBStop() { engine.Stop() }

// WBStatus returns JSON to free with WBFree.
//
//export WBStatus
func WBStatus() *C.char {
	b, _ := json.Marshal(engine.Snapshot())
	return C.CString(string(b))
}

//export WBFree
func WBFree(p *C.char) { C.free(unsafe.Pointer(p)) }

func main() {}
