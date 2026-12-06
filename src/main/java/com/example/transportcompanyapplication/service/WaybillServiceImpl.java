package com.example.transportcompanyapplication.service;

import com.example.transportcompanyapplication.dto.WaybillInfo;
import com.example.transportcompanyapplication.dto.WaybillRequest;
import com.example.transportcompanyapplication.dto.WaybillResponse;
import com.example.transportcompanyapplication.exceptions.ResourceNotFoundException;
import com.example.transportcompanyapplication.model.Car;
import com.example.transportcompanyapplication.model.Driver;
import com.example.transportcompanyapplication.model.Route;
import com.example.transportcompanyapplication.model.Waybill;
import com.example.transportcompanyapplication.repository.CarRepository;
import com.example.transportcompanyapplication.repository.DriverRepository;
import com.example.transportcompanyapplication.repository.InspectionRepository;
import com.example.transportcompanyapplication.repository.MedicalCheckRepository;
import com.example.transportcompanyapplication.repository.RouteRepository;
import com.example.transportcompanyapplication.repository.WaybillRepository;
import com.example.transportcompanyapplication.service.api.ReleaseService;
import com.example.transportcompanyapplication.service.api.WaybillService;
import org.springframework.stereotype.Service;

import java.sql.Timestamp;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;

@Service
public class WaybillServiceImpl implements WaybillService {
    private final WaybillRepository waybillRepository;
    private final CarRepository carRepository;
    private final DriverRepository driverRepository;
    private final RouteRepository routeRepository;
    private final InspectionRepository inspectionRepository;
    private final MedicalCheckRepository medicalCheckRepository;
    private final ReleaseService releaseService;

    public WaybillServiceImpl(WaybillRepository waybillRepository, CarRepository carRepository,
                              DriverRepository driverRepository, RouteRepository routeRepository,
                              InspectionRepository inspectionRepository, MedicalCheckRepository medicalCheckRepository,
                              ReleaseService releaseService) {
        this.waybillRepository = waybillRepository;
        this.carRepository = carRepository;
        this.driverRepository = driverRepository;
        this.routeRepository = routeRepository;
        this.inspectionRepository = inspectionRepository;
        this.medicalCheckRepository = medicalCheckRepository;
        this.releaseService = releaseService;
    }

    @Override
    public List<WaybillInfo> getActual() {
        SimpleDateFormat format = new SimpleDateFormat("HH:mm");
        List<WaybillInfo> result = new ArrayList<>();
        for (Waybill waybill : waybillRepository.findActual()) {
            Car car = carRepository.findById(waybill.getCarId()).orElseThrow(
                    () -> new ResourceNotFoundException("Car with id = " + waybill.getCarId() + " not found!")
            );
            Driver driver = driverRepository.findById(waybill.getDriverId()).orElse(null);
            Route route = routeRepository.findById(waybill.getRouteId()).orElse(null);
            WaybillInfo info = new WaybillInfo();
            info.setId(waybill.getId());
            info.setNumber(waybill.getNumber());
            info.setIssued(format.format(waybill.getIssuedAt()));
            info.setClosed(waybill.getClosedAt() == null ? null : format.format(waybill.getClosedAt()));
            double kilometrageIn = waybill.getKilometrageIn() == null ? car.getKilometrage() : waybill.getKilometrageIn();
            info.setDistance(Math.round((kilometrageIn - waybill.getKilometrageOut()) * 10) / 10.0);
            info.setGarageNo(car.getGarageNo());
            info.setCar(car.getBrand() + " " + car.getModel());
            info.setRoute(route == null ? null : route.getNumber());
            info.setDriver(driver == null ? null : driver.getLastName() + " " + driver.getFirstName().charAt(0) + ".");
            result.add(info);
        }
        return result;
    }

    @Override
    public WaybillResponse release(WaybillRequest request) {
        WaybillResponse response = new WaybillResponse();
        List<String> reasons = releaseService.checkRelease(request.getCarId(), request.getDriverId());
        if (!reasons.isEmpty()) {
            response.setReleased(false);
            response.setReasons(reasons);
            return response;
        }
        String number = "ПЛ-" + new SimpleDateFormat("yyyyMMdd").format(new Date()) + "-"
                + String.format("%03d", waybillRepository.countToday() + 1);
        Waybill waybill = new Waybill();
        waybill.setNumber(number);
        waybill.setCarId(request.getCarId());
        waybill.setDriverId(request.getDriverId());
        waybill.setRouteId(request.getRouteId());
        waybill.setInspectionId(inspectionRepository.findTodayPassedId(request.getCarId()));
        waybill.setMedicalCheckId(medicalCheckRepository.findTodayAdmittedId(request.getDriverId()));
        waybillRepository.save(waybill);
        response.setReleased(true);
        response.setNumber(number);
        return response;
    }

    @Override
    public void close(Long id) {
        Waybill waybill = waybillRepository.findById(id).orElseThrow(
                () -> new ResourceNotFoundException("Waybill with id = " + id + " not found!")
        );
        if (waybill.getClosedAt() == null) {
            waybill.setClosedAt(new Timestamp(System.currentTimeMillis()));
            waybillRepository.update(waybill);
        }
    }
}
