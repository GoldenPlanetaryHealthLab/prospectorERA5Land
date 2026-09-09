# Download ERA5 Job


In this notebook, we’ll define the general purpose Python function that
calls the CDS API to retrieve data from the ERA5 dataset. It’s
thankfully a common function that is reusable and has been implemented
by several folks, so we’ll just take that and adapt it.

``` python
from typing import Dict, Any
from pyprojroot import here
from pathlib import Path
import cdsapi

def download_era5(
    request_dict: Dict[str, Any],
    output_dir: Path = here() / "data" / "intermediates" / "download_era5_nb",
    dry_run: bool = True
    ) -> str:
    """
    Downloads ERA5 data from the CDS API based on the provided request parameters.
    """
    request_dict = request_dict.copy()

    dataset = request_dict.pop("dataset")
    
    output_dir.mkdir(parents=True, exist_ok=True)
    output_file = Path(output_dir) / f'{request_dict["country"]}_{dataset}_{request_dict["variable"]}_{request_dict["year"]}-{request_dict["month"]}.grib'
 
    assert output_file.parent.exists(), f"Output directory {output_file.parent} does not exist."
    
    # process the country to a bounding box
    box = get_country_bbox(request_dict["country"])
    request_dict["area"] = box
    request_dict.pop("country")

    # add the correct number of days
    import calendar
    days_in_month = calendar.monthrange(
        int(request_dict["year"]),
        int(request_dict["month"])
    )[1]

    request_dict["day"] = [str(d).zfill(2) for d in range(1, days_in_month + 1)]

    print(f"Request: {request_dict} to {output_file}")
    
    if not dry_run:
        print(f"Downloading data for {dataset} {request_dict['variable']} {request_dict['year']}-{request_dict['month']} to {output_file}")
        
        if output_file.exists():
            print("File exists. Nothing to do.")
            return str(output_file)
        client = cdsapi.Client()
        client.retrieve(dataset, request_dict, str(output_file))

        assert output_file.exists(), f"Failed to download data for {dataset} {request_dict['variable']} {request_dict['year']}-{request_dict['month']}"

        return str(output_file)
    else:
        print(f"Ran dry run for {dataset} {request_dict['variable']} {request_dict['year']}-{request_dict['month']}")
        output_file.touch()
        return str(output_file)
```

In addition, we’ll need a convenience function to fetch the bounding box
for each given country code, which is provided by the
`countryboundingboxes` package:

``` python
from country_bounding_boxes import country_subunits_by_iso_code

def get_country_bbox(iso_code: str) -> list:
    """
    Returns the bounding box for a given country code in the format (lon_min, lat_min, lon_max, lat_max).
    """
    box = [x.bbox for x in country_subunits_by_iso_code(iso_code)].pop()
    return [box[3], box[0], box[1], box[2]]
```

And finally here is the execution itself:

``` python
request = {
    "country": country,
    "dataset": dataset,
    "variable": variable,
    "year": str(year),
    "month": str(month),
    #"day": [str(d).zfill(2) for d in day],
    "time": time,
    "data_format": data_format,
    "download_format": download_format,
    "product_type": "reanalysis"
}

import datetime
import os
now = datetime.datetime.now()
print(f"Starting download at {now}, PID: {os.getpid()}")
print(request)
result = download_era5(request, output_dir=here() / "data" / "intermediates" / "download_era5_nb", dry_run=False)
end = datetime.datetime.now()
print(f"Finished download at {end}, took {end - now}")
print("Final result:", result)
```

    Starting download at 2026-08-21 12:23:02.892897, PID: 3878012
    {'country': 'MDG', 'dataset': 'reanalysis-era5-single-levels', 'variable': 'surface_solar_radiation_downwards', 'year': '2018', 'month': '08', 'time': ['00:00', '01:00', '02:00', '03:00', '04:00', '05:00', '06:00', '07:00', '08:00', '09:00', '10:00', '11:00', '12:00', '13:00', '14:00', '15:00', '16:00', '17:00', '18:00', '19:00', '20:00', '21:00', '22:00', '23:00'], 'data_format': 'grib', 'download_format': 'unarchived', 'product_type': 'reanalysis'}
    Request: {'variable': 'surface_solar_radiation_downwards', 'year': '2018', 'month': '08', 'time': ['00:00', '01:00', '02:00', '03:00', '04:00', '05:00', '06:00', '07:00', '08:00', '09:00', '10:00', '11:00', '12:00', '13:00', '14:00', '15:00', '16:00', '17:00', '18:00', '19:00', '20:00', '21:00', '22:00', '23:00'], 'data_format': 'grib', 'download_format': 'unarchived', 'product_type': 'reanalysis', 'area': [-12.0795898437, 43.2571289063, -25.5705078125, 50.4827148438], 'day': ['01', '02', '03', '04', '05', '06', '07', '08', '09', '10', '11', '12', '13', '14', '15', '16', '17', '18', '19', '20', '21', '22', '23', '24', '25', '26', '27', '28', '29', '30', '31']} to /work/data/intermediates/download_era5_nb/MDG_reanalysis-era5-single-levels_surface_solar_radiation_downwards_2018-08.grib
    Downloading data for reanalysis-era5-single-levels surface_solar_radiation_downwards 2018-08 to /work/data/intermediates/download_era5_nb/MDG_reanalysis-era5-single-levels_surface_solar_radiation_downwards_2018-08.grib

    2026-08-21 12:23:06,262 INFO Request ID is 701ab0e6-3bd6-40db-ac24-5e16daa0d024
    2026-08-21 12:23:06,390 INFO status has been updated to accepted
    Recovering from connection error [HTTPSConnectionPool(host='cds.climate.copernicus.eu', port=443): Max retries exceeded with url: /api/retrieve/v1/jobs/701ab0e6-3bd6-40db-ac24-5e16daa0d024?log=True&request=True (Caused by NameResolutionError("HTTPSConnection(host='cds.climate.copernicus.eu', port=443): Failed to resolve 'cds.climate.copernicus.eu' ([Errno -2] Name or service not known)"))], attempt 1 of 500
    Retrying in 120 seconds
    2026-08-21 14:14:06,376 INFO status has been updated to running
    2026-08-21 14:16:06,755 INFO status has been updated to successful

    13217a8e84234b211f513b9cd5f1ffec.grib:   0%|          | 0.00/2.22M [00:00<?, ?B/s]

    Finished download at 2026-08-21 14:16:08.760870, took 1:53:05.867973
    Final result: /work/data/intermediates/download_era5_nb/MDG_reanalysis-era5-single-levels_surface_solar_radiation_downwards_2018-08.grib
