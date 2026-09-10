# Run One Parameterized ERA5 CDS Download


<div class="manual-prereq" title="Confirm One Valid Request">

This page is parameterized by `country`, `dataset`, `variable`, `year`,
`month`, `time`, `data_format`, `download_format`, and `output_dir`. A
live run also requires valid CDS API credentials and the Python packages
`cdsapi`, `pyprojroot`, and `country_bounding_boxes` in the `python3`
kernel.

The `targets` adapter supplies one monthly configuration. This page
derives the day list itself, preventing callers from accidentally
requesting invalid calendar dates.

</div>

<div class="manual-procedure" title="Construct the CDS Request">

``` python
from pathlib import Path
from typing import Any, Dict

import cdsapi
from pyprojroot import here
```

The download function copies its request before adding the CDS bounding
box and calendar-aware day list, so constructing a request does not
mutate the parameters retained by the execution record.

``` python
def download_era5(
    request_dict: Dict[str, Any],
    output_dir: Path = here() / "data" / "intermediates" / "download_era5_nb",
    dry_run: bool = True,
) -> str:
    """Retrieve one country, dataset, variable, and month from the CDS API."""
    request_dict = request_dict.copy()
    dataset = request_dict.pop("dataset")

    output_dir = Path(output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    output_file = output_dir / (
        f'{request_dict["country"]}_{dataset}_{request_dict["variable"]}_'
        f'{request_dict["year"]}-{request_dict["month"]}.grib'
    )

    box = get_country_bbox(request_dict["country"])
    request_dict["area"] = box
    request_dict.pop("country")

    import calendar

    days_in_month = calendar.monthrange(
        int(request_dict["year"]), int(request_dict["month"])
    )[1]
    request_dict["day"] = [str(day).zfill(2) for day in range(1, days_in_month + 1)]

    print(f"Request: {request_dict} to {output_file}")

    if dry_run:
        print(
            f"Ran dry run for {dataset} {request_dict['variable']} "
            f"{request_dict['year']}-{request_dict['month']}"
        )
        output_file.touch()
        return str(output_file)

    if output_file.exists():
        print("File exists. Nothing to do.")
        return str(output_file)

    print(
        f"Downloading data for {dataset} {request_dict['variable']} "
        f"{request_dict['year']}-{request_dict['month']} to {output_file}"
    )
    client = cdsapi.Client()
    client.retrieve(dataset, request_dict, str(output_file))

    assert output_file.exists(), (
        f"Failed to download data for {dataset} {request_dict['variable']} "
        f"{request_dict['year']}-{request_dict['month']}"
    )
    return str(output_file)
```

``` python
from country_bounding_boxes import country_subunits_by_iso_code


def get_country_bbox(iso_code: str) -> list:
    """Return the CDS [north, west, south, east] bounding box for an ISO code."""
    box = [subunit.bbox for subunit in country_subunits_by_iso_code(iso_code)].pop()
    return [box[3], box[0], box[1], box[2]]
```

</div>

<div class="manual-procedure"
title="Retrieve an Idempotent Monthly Artifact">

The output filename encodes country, dataset, variable, year, and month.
A live request returns an existing GRIB unchanged; otherwise it asks CDS
for the whole valid month at the supplied times. The adapter uses
`dry_run=False`.

``` python
request = {
    "country": country,
    "dataset": dataset,
    "variable": variable,
    "year": str(year),
    "month": str(month),
    "time": time,
    "data_format": data_format,
    "download_format": download_format,
    "product_type": "reanalysis",
}

import datetime
import os

started_at = datetime.datetime.now()
print(f"Starting download at {started_at}, PID: {os.getpid()}")
print(request)
result = download_era5(request, output_dir=Path(output_dir), dry_run=False)
finished_at = datetime.datetime.now()
print(f"Finished download at {finished_at}, took {finished_at - started_at}")
print("Final result:", result)
```

</div>

<div class="manual-check" title="Check the Download Result">

For a non-network test, call
`download_era5(request, Path(output_dir), dry_run=True)` in an isolated
temporary output directory and verify that the named placeholder exists.
A live check is separately gated by CDS credentials: it must verify that
the returned GRIB exists and has nonzero size before being used as a
completed pipeline artifact.

</div>
