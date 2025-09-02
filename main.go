package main

import (
	"context"
	"flag"
	"fmt"
	"os"
	"os/exec"
	"os/signal"
	"path"
	"syscall"
	"time"
)

const usage = `
sqlite-backupper - minial sqlite backup manager

Usage:
	sqlite-backupper [FLAGS...] path/to/input/db /path/to/output/dir

Flags:
	--keep, -k:  Number of backups to keep, defaults to 10
	--help, -h:  Print this help and exit
`

var errMissingArg = fmt.Errorf("missing arg: %s", usage)

func main() {
	if err := run(context.Background(), os.Args[1:]); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}

func run(ctx context.Context, args []string) error {
	ctx, cancel := signal.NotifyContext(ctx, syscall.SIGINT, syscall.SIGTERM)
	defer cancel()

	app := &app{}

	flags := flag.NewFlagSet("sqlite-backupper", flag.ExitOnError)

	flags.IntVar(&app.numEntriesToKeep, "keep", 10, "")
	flags.IntVar(&app.numEntriesToKeep, "k", 10, "")

	err := flags.Parse(args)
	if err != nil {
		return err
	}

	if flags.NArg() != 2 {
		return errMissingArg
	}

	app.inputDBPath = flags.Arg(0)
	app.outputDirPath = flags.Arg(1)

	return app.run(ctx)
}

type app struct {
	inputDBPath      string
	outputDirPath    string
	numEntriesToKeep int
}

func (app *app) run(ctx context.Context) error {
	inputDBPath := app.inputDBPath

	stat, err := os.Stat(inputDBPath)
	if err != nil {
		return err
	}

	if stat.IsDir() {
		return fmt.Errorf("%s exists, but is a directory", inputDBPath) //nolint:err113
	}

	err = os.MkdirAll(app.outputDirPath, 0o755)
	if err != nil {
		return fmt.Errorf("error creating output dir: %w", err)
	}

	outputPath := path.Join(app.outputDirPath, fmt.Sprintf("%s-%d", path.Base(inputDBPath), time.Now().Unix()))

	cmd := exec.CommandContext(ctx, "/sqlite3_rsync", "-v", inputDBPath, outputPath)
	cmd.Stdin = os.Stdin
	cmd.Stdout = os.Stdout
	cmd.Stderr = os.Stderr

	err = cmd.Run()
	if err != nil {
		return err
	}

	entries, err := os.ReadDir(app.outputDirPath)
	if err != nil {
		return err
	}

	if len(entries) < app.numEntriesToKeep {
		return nil
	}

	diff := len(entries) - app.numEntriesToKeep

	for i := range diff {
		err = os.Remove(path.Join(app.outputDirPath, entries[i].Name()))
		if err != nil {
			return err
		}
	}

	return nil
}
