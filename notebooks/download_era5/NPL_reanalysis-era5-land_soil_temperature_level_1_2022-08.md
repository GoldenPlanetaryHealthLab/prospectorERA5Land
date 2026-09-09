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

    Starting download at 2026-08-27 05:01:34.439767, PID: 1537589
    {'country': 'NPL', 'dataset': 'reanalysis-era5-land', 'variable': 'soil_temperature_level_1', 'year': '2022', 'month': '08', 'time': ['00:00', '01:00', '02:00', '03:00', '04:00', '05:00', '06:00', '07:00', '08:00', '09:00', '10:00', '11:00', '12:00', '13:00', '14:00', '15:00', '16:00', '17:00', '18:00', '19:00', '20:00', '21:00', '22:00', '23:00'], 'data_format': 'grib', 'download_format': 'unarchived', 'product_type': 'reanalysis'}
    Request: {'variable': 'soil_temperature_level_1', 'year': '2022', 'month': '08', 'time': ['00:00', '01:00', '02:00', '03:00', '04:00', '05:00', '06:00', '07:00', '08:00', '09:00', '10:00', '11:00', '12:00', '13:00', '14:00', '15:00', '16:00', '17:00', '18:00', '19:00', '20:00', '21:00', '22:00', '23:00'], 'data_format': 'grib', 'download_format': 'unarchived', 'product_type': 'reanalysis', 'area': [30.3875, 80.0516601563, 26.3603027344, 88.1615234375], 'day': ['01', '02', '03', '04', '05', '06', '07', '08', '09', '10', '11', '12', '13', '14', '15', '16', '17', '18', '19', '20', '21', '22', '23', '24', '25', '26', '27', '28', '29', '30', '31']} to /work/data/intermediates/download_era5_nb/NPL_reanalysis-era5-land_soil_temperature_level_1_2022-08.grib
    Downloading data for reanalysis-era5-land soil_temperature_level_1 2022-08 to /work/data/intermediates/download_era5_nb/NPL_reanalysis-era5-land_soil_temperature_level_1_2022-08.grib

    2026-08-27 05:01:35,246 INFO Request ID is 8bcfbc42-138e-4dc0-b46f-fa82082230c3
    2026-08-27 05:01:35,378 INFO status has been updated to accepted
    2026-08-27 09:07:01,601 INFO status has been updated to running
    2026-08-27 09:09:01,938 INFO status has been updated to successful

    9ad3f7d9704f02c56eee70ee425a25c4.grib:   0%|          | 0.00/4.67M [00:00<?, ?B/s]

    Finished download at 2026-08-27 09:09:03.951370, took 4:07:29.511603
    Final result: /work/data/intermediates/download_era5_nb/NPL_reanalysis-era5-land_soil_temperature_level_1_2022-08.grib
