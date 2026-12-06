package com.example.transportcompanyapplication.service;

import com.example.transportcompanyapplication.dto.DriverMedicalStatus;
import com.example.transportcompanyapplication.dto.MedicalCheckRequest;
import com.example.transportcompanyapplication.exceptions.ResourceNotFoundException;
import com.example.transportcompanyapplication.model.Driver;
import com.example.transportcompanyapplication.model.MedicalCheck;
import com.example.transportcompanyapplication.model.User;
import com.example.transportcompanyapplication.repository.DriverRepository;
import com.example.transportcompanyapplication.repository.MedicalCheckRepository;
import com.example.transportcompanyapplication.repository.UserRepository;
import com.example.transportcompanyapplication.service.api.MedicalCheckService;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;

import java.sql.Date;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.List;

@Service
public class MedicalCheckServiceImpl implements MedicalCheckService {
    private final MedicalCheckRepository medicalCheckRepository;
    private final DriverRepository driverRepository;
    private final UserRepository userRepository;

    public MedicalCheckServiceImpl(MedicalCheckRepository medicalCheckRepository, DriverRepository driverRepository,
                                   UserRepository userRepository) {
        this.medicalCheckRepository = medicalCheckRepository;
        this.driverRepository = driverRepository;
        this.userRepository = userRepository;
    }

    @Override
    public List<DriverMedicalStatus> getDriversStatus() {
        SimpleDateFormat dateFormat = new SimpleDateFormat("dd.MM.yyyy");
        SimpleDateFormat timeFormat = new SimpleDateFormat("HH:mm");
        Date today = new Date(System.currentTimeMillis());
        List<DriverMedicalStatus> result = new ArrayList<>();
        for (Driver driver : driverRepository.findAll(Sort.by("lastName", "firstName"))) {
            DriverMedicalStatus status = new DriverMedicalStatus();
            status.setId(driver.getId());
            status.setName(driver.getLastName() + " " + driver.getFirstName() + " " + driver.getMiddleName());
            status.setLicense(driver.getDrivingLicense());
            status.setLicenseValidTo(dateFormat.format(driver.getLicenseValidTo()));
            status.setLicenseExpired(driver.getLicenseValidTo().before(today)
                    && !dateFormat.format(driver.getLicenseValidTo()).equals(dateFormat.format(today)));
            MedicalCheck check = medicalCheckRepository.findTodayByDriver(driver.getId());
            if (check != null) {
                status.setAdmitted(check.getAdmitted());
                status.setTime(timeFormat.format(check.getCheckedAt()));
            }
            result.add(status);
        }
        return result;
    }

    @Override
    public MedicalCheck save(MedicalCheckRequest request, String medicLogin) {
        driverRepository.findById(request.getDriverId()).orElseThrow(
                () -> new ResourceNotFoundException("Driver with id = " + request.getDriverId() + " not found!")
        );
        User medic = userRepository.findByLogin(medicLogin).orElse(null);
        MedicalCheck check = new MedicalCheck();
        check.setDriverId(request.getDriverId());
        check.setAdmitted(Boolean.TRUE.equals(request.getAdmitted()));
        check.setMedicId(medic == null ? null : medic.getId().longValue());
        return medicalCheckRepository.save(check);
    }
}
